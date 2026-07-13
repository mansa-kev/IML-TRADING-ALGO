//+------------------------------------------------------------------+
//|                                             IML_PMOR_Engine.mqh  |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_PMOR_ENGINE_MQH
#define IML_PMOR_ENGINE_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"
#include "../Core/IML_Config.mqh"
#include "../Core/IML_StateStore.mqh"
#include "../Market/IML_SessionEngine.mqh"
#include "../Market/IML_VWAP_Module.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_PMOR_Engine                                           |
//| Proprietary Momentum / Oscillation Range evaluation engine.       |
//+------------------------------------------------------------------+
class CIML_PMOR_Engine
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   string                 m_symbol;
   ENUM_TIMEFRAMES        m_timeframe;
   
   CIML_Config*           m_config;
   CIML_StateStore*       m_state_store;
   CIML_SessionEngine*    m_session_engine;
   
   // Engine settings
   int                    m_rsi_period;
   int                    m_bollinger_period;
   double                 m_bollinger_deviation;

   // Range thresholds
   double                 m_min_width_points;
   double                 m_max_width_points;
   
   // Breakout settings
   double                 m_min_rr;
   double                 m_tp1_r;
   double                 m_tp2_r;
   
   // Breakout tracking
   datetime               m_last_long_signal_time;
   datetime               m_last_short_signal_time;

   // Helpers
   SessionType            GetCurrentSymbolSession();
   datetime               GetPMORStartTime(datetime time_val);
   bool                   GetHighLowBetweenTimes(datetime start, datetime end, double &high, double &low);
   bool                   ValidateRange(double high, double low);
   void                   UpdatePMORRange();

public:
   CIML_PMOR_Engine();
  ~CIML_PMOR_Engine();

   bool     Initialize(string symbol, CIML_Config* config, CIML_StateStore* state, CIML_SessionEngine* session, ENUM_TIMEFRAMES tf = PERIOD_M15);
   void     Deinitialize();

   // Configurable range thresholds
   void     SetRangeThresholds(double min_points, double max_points);

   // Core evaluation signal (Returns direction BUY, SELL or NEUTRAL)
   ENUM_IML_TRADE_DIRECTION EvaluateSignal();
   
   // Continuation Breakout evaluation
   bool     EvaluateContinuationBreakout(SignalCandidate &candidate, CIML_VWAP_Module* vwap_module = NULL);

   // Exhaustion Reversal evaluation
   bool     EvaluateExhaustionReversal(SignalCandidate &candidate, CIML_VWAP_Module* vwap_module = NULL);

   // Exhaustion Reversal Helpers
   bool     GetBreakoutLegStats(int breakout_direction, double &origin, double &extreme, double &size, double &midpoint);
   double   GetExhaustionScore(int breakout_direction);
   double   GetReversalTriggerScore(int breakout_direction);
   double   GetVWAPDeviationScore(CIML_VWAP_Module* vwap_module);

   // Indicator properties
   double   GetRelativeStrengthIndex();
   bool     GetBollingerBands(double &upper, double &middle, double &lower);

   // Range builder exposures
   bool     IsRangeBuilding();
   bool     IsRangeLocked();
   bool     GetPMORRange(PMORRange &range);
   bool     IsExecutionWindowOpen();

   // Trackers
   double   GetPMORHigh();
   double   GetPMORLow();
   double   GetPMORMidpoint();
   double   GetPMORWidth();

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_PMOR_Engine::CIML_PMOR_Engine() : m_status(IML_STATUS_UNINITIALIZED),
                                       m_symbol(""),
                                       m_timeframe(PERIOD_M15),
                                       m_config(NULL),
                                       m_state_store(NULL),
                                       m_session_engine(NULL),
                                       m_rsi_period(14),
                                       m_bollinger_period(20),
                                       m_bollinger_deviation(2.0),
                                       m_min_width_points(50.0),
                                       m_max_width_points(10000.0),
                                       m_min_rr(1.0),
                                       m_tp1_r(1.5),
                                       m_tp2_r(3.0),
                                       m_last_long_signal_time(0),
                                       m_last_short_signal_time(0)
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_PMOR_Engine::~CIML_PMOR_Engine()
{
}

//+------------------------------------------------------------------+
//| Initialize Engine parameters                                     |
//+------------------------------------------------------------------+
bool CIML_PMOR_Engine::Initialize(string symbol, CIML_Config* config, CIML_StateStore* state, CIML_SessionEngine* session, ENUM_TIMEFRAMES tf = PERIOD_M15)
{
   m_status = IML_STATUS_INITIALIZING;
   m_symbol = symbol;
   m_timeframe = tf;
   m_config = config;
   m_state_store = state;
   m_session_engine = session;

   m_rsi_period = 14;
   m_bollinger_period = 20;
   m_bollinger_deviation = 2.0;

   m_min_width_points = 50.0;
   m_max_width_points = 10000.0;

   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Terminate PMOR Engine                                            |
//+------------------------------------------------------------------+
void CIML_PMOR_Engine::Deinitialize()
{
   m_config = NULL;
   m_state_store = NULL;
   m_session_engine = NULL;
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Set Configurable range width bounds (in Points)                  |
//+------------------------------------------------------------------+
void CIML_PMOR_Engine::SetRangeThresholds(double min_points, double max_points)
{
   m_min_width_points = min_points;
   m_max_width_points = max_points;
}

//+------------------------------------------------------------------+
//| Evaluates mean-reversion overbought/oversold boundaries          |
//+------------------------------------------------------------------+
ENUM_IML_TRADE_DIRECTION CIML_PMOR_Engine::EvaluateSignal()
{
   if(m_status != IML_STATUS_READY)
      return IML_DIRECTION_NEUTRAL;

   double rsi = GetRelativeStrengthIndex();
   double upper_bb = 0.0, middle_bb = 0.0, lower_bb = 0.0;
   
   if(!GetBollingerBands(upper_bb, middle_bb, lower_bb))
   {
      return IML_DIRECTION_NEUTRAL;
   }

   double bid = SymbolInfoDouble(m_symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(m_symbol, SYMBOL_ASK);

   // Oversold: Price below lower band and RSI is oversold (< 30.0) -> Trigger BUY
   if(ask <= lower_bb && rsi <= 30.0 && rsi > 0.0)
   {
      return IML_DIRECTION_BUY;
   }

   // Overbought: Price above upper band and RSI is overbought (> 70.0) -> Trigger SELL
   if(bid >= upper_bb && rsi >= 70.0)
   {
      return IML_DIRECTION_SELL;
   }

   return IML_DIRECTION_NEUTRAL;
}

//+------------------------------------------------------------------+
//| Retrieves RSI value via system indicator handles                 |
//+------------------------------------------------------------------+
double CIML_PMOR_Engine::GetRelativeStrengthIndex()
{
   int handle = iRSI(m_symbol, m_timeframe, m_rsi_period, PRICE_CLOSE);
   if(handle == INVALID_HANDLE)
   {
      return -1.0;
   }

   double val[1];
   if(CopyBuffer(handle, 0, 0, 1, val) <= 0)
   {
      IndicatorRelease(handle);
      return -1.0;
   }

   IndicatorRelease(handle);
   return val[0];
}

//+------------------------------------------------------------------+
//| Retrieves Bollinger Bands boundary offsets                        |
//+------------------------------------------------------------------+
bool CIML_PMOR_Engine::GetBollingerBands(double &upper, double &middle, double &lower)
{
   int handle = iBands(m_symbol, m_timeframe, m_bollinger_period, 0, m_bollinger_deviation, PRICE_CLOSE);
   if(handle == INVALID_HANDLE)
   {
      return false;
   }

   double up[1], mid[1], dn[1];
   if(CopyBuffer(handle, BASE_LINE, 0, 1, mid) <= 0 ||
      CopyBuffer(handle, UPPER_BAND, 0, 1, up) <= 0 ||
      CopyBuffer(handle, LOWER_BAND, 0, 1, dn) <= 0)
   {
      IndicatorRelease(handle);
      return false;
   }

   upper  = up[0];
   middle = mid[0];
   lower  = dn[0];

   IndicatorRelease(handle);
   return true;
}

//+------------------------------------------------------------------+
//| Check if today's range is currently building                     |
//+------------------------------------------------------------------+
bool CIML_PMOR_Engine::IsRangeBuilding()
{
   if(m_session_engine == NULL) return false;
   SessionType session = GetCurrentSymbolSession();
   if(session == SESSION_NONE) return false;
   return m_session_engine->IsPMORBuildingWindow(session, TimeCurrent());
}

//+------------------------------------------------------------------+
//| Check if today's range has locked                                |
//+------------------------------------------------------------------+
bool CIML_PMOR_Engine::IsRangeLocked()
{
   if(m_session_engine == NULL) return false;
   SessionType session = GetCurrentSymbolSession();
   if(session == SESSION_NONE) return false;
   datetime now = TimeCurrent();
   datetime end_time = m_session_engine->GetPMORLockTime(session, now);
   return (now >= end_time);
}

//+------------------------------------------------------------------+
//| Expose full PMOR Range details                                   |
//+------------------------------------------------------------------+
bool CIML_PMOR_Engine::GetPMORRange(PMORRange &range)
{
   if(m_state_store == NULL) return false;
   UpdatePMORRange();
   return m_state_store->GetPMORRange(m_symbol, range);
}

//+------------------------------------------------------------------+
//| Verify execution window after PMOR range locks                   |
//+------------------------------------------------------------------+
bool CIML_PMOR_Engine::IsExecutionWindowOpen()
{
   if(m_session_engine == NULL || m_state_store == NULL) return false;
   SessionType session = GetCurrentSymbolSession();
   if(session == SESSION_NONE) return false;
   
   if(!m_session_engine->IsPMORExecutionWindow(session, TimeCurrent()))
      return false;
      
   PMORRange range;
   if(!m_state_store->GetPMORRange(m_symbol, range))
      return false;
      
   bool valid = (session == SESSION_LONDON) ? range.london_valid : range.ny_valid;
   return valid;
}

//+------------------------------------------------------------------+
//| Track PMOR High value                                            |
//+------------------------------------------------------------------+
double CIML_PMOR_Engine::GetPMORHigh()
{
   PMORRange range;
   if(!GetPMORRange(range)) return 0.0;
   SessionType session = GetCurrentSymbolSession();
   return (session == SESSION_LONDON) ? range.london_high : range.ny_high;
}

//+------------------------------------------------------------------+
//| Track PMOR Low value                                             |
//+------------------------------------------------------------------+
double CIML_PMOR_Engine::GetPMORLow()
{
   PMORRange range;
   if(!GetPMORRange(range)) return 0.0;
   SessionType session = GetCurrentSymbolSession();
   return (session == SESSION_LONDON) ? range.london_low : range.ny_low;
}

//+------------------------------------------------------------------+
//| Compute range midpoint                                           |
//+------------------------------------------------------------------+
double CIML_PMOR_Engine::GetPMORMidpoint()
{
   double high = GetPMORHigh();
   double low = GetPMORLow();
   if(high <= 0.0 || low <= 0.0) return 0.0;
   return (high + low) / 2.0;
}

//+------------------------------------------------------------------+
//| Compute range width (High - Low)                                 |
//+------------------------------------------------------------------+
double CIML_PMOR_Engine::GetPMORWidth()
{
   double high = GetPMORHigh();
   double low = GetPMORLow();
   if(high <= 0.0 || low <= 0.0) return 0.0;
   return (high - low);
}

//+------------------------------------------------------------------+
//| Private: Get standard mapped session for this symbol             |
//+------------------------------------------------------------------+
SessionType CIML_PMOR_Engine::GetCurrentSymbolSession()
{
   if(m_session_engine == NULL) return SESSION_NONE;
   if(m_session_engine->IsSymbolSessionAllowed(m_symbol, SESSION_LONDON))
      return SESSION_LONDON;
   if(m_session_engine->IsSymbolSessionAllowed(m_symbol, SESSION_NEWYORK))
      return SESSION_NEWYORK;
   return SESSION_NONE;
}

//+------------------------------------------------------------------+
//| Private: Compute PMOR Start time today                           |
//+------------------------------------------------------------------+
datetime CIML_PMOR_Engine::GetPMORStartTime(datetime time_val)
{
   if(m_config == NULL) return 0;
   MqlDateTime dt;
   TimeToStruct(time_val, dt);
   SessionType session = GetCurrentSymbolSession();
   string start_str = (session == SESSION_LONDON) ? m_config->LondonPMORStart() : m_config->NewYorkPMORStart();
   dt.hour = (int)StringToInteger(StringSubstr(start_str, 0, 2));
   dt.min = (int)StringToInteger(StringSubstr(start_str, 3, 2));
   dt.sec = 0;
   return StructToTime(dt);
}

//+------------------------------------------------------------------+
//| Private: Copy high/low levels from bars between timestamps        |
//+------------------------------------------------------------------+
bool CIML_PMOR_Engine::GetHighLowBetweenTimes(datetime start, datetime end, double &high, double &low)
{
   MqlRates rates[];
   int copied = CopyRates(m_symbol, m_timeframe, start, end, rates);
   if(copied <= 0) return false;

   high = rates[0].high;
   low = rates[0].low;

   for(int i = 1; i < copied; i++)
   {
      if(rates[i].high > high) high = rates[i].high;
      if(rates[i].low < low) low = rates[i].low;
   }
   return true;
}

//+------------------------------------------------------------------+
//| Private: Validate if range width meets threshold criteria         |
//+------------------------------------------------------------------+
bool CIML_PMOR_Engine::ValidateRange(double high, double low)
{
   if(high <= low) return false;
   double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   if(point == 0.0) return false;

   double width_points = (high - low) / point;
   
   if(width_points < m_min_width_points || width_points > m_max_width_points)
   {
      return false;
   }

   return true;
}

//+------------------------------------------------------------------+
//| Private: Dynamic builder to update, lock and store PMORRange     |
//+------------------------------------------------------------------+
void CIML_PMOR_Engine::UpdatePMORRange()
{
   if(m_status != IML_STATUS_READY) return;
   if(m_session_engine == NULL || m_state_store == NULL || m_config == NULL) return;

   SessionType session = GetCurrentSymbolSession();
   if(session == SESSION_NONE) return;

   datetime now = TimeCurrent();
   datetime start_time = GetPMORStartTime(now);
   datetime end_time = m_session_engine->GetPMORLockTime(session, now);

   PMORRange range;
   if(!m_state_store->GetPMORRange(m_symbol, range))
   {
      ZeroMemory(range);
   }

   // Reset on new day
   datetime current_range_start = (session == SESSION_LONDON) ? range.london_start : range.ny_start;
   if(current_range_start > 0)
   {
      MqlDateTime dt_now, dt_range;
      TimeToStruct(now, dt_now);
      TimeToStruct(current_range_start, dt_range);
      if(dt_now.day != dt_range.day || dt_now.mon != dt_range.mon || dt_now.year != dt_range.year)
      {
         if(session == SESSION_LONDON)
         {
            range.london_start = 0;
            range.london_end = 0;
            range.london_high = 0.0;
            range.london_low = 0.0;
            range.london_valid = false;
         }
         else
         {
            range.ny_start = 0;
            range.ny_end = 0;
            range.ny_high = 0.0;
            range.ny_low = 0.0;
            range.ny_valid = false;
         }
      }
   }

   // Update inside building window
   if(m_session_engine->IsPMORBuildingWindow(session, now))
   {
      double high = 0.0, low = 0.0;
      if(GetHighLowBetweenTimes(start_time, now, high, low))
      {
         if(session == SESSION_LONDON)
         {
            range.london_start = start_time;
            range.london_end = end_time;
            range.london_high = high;
            range.london_low = low;
            range.london_valid = ValidateRange(high, low);
         }
         else
         {
            range.ny_start = start_time;
            range.ny_end = end_time;
            range.ny_high = high;
            range.ny_low = low;
            range.ny_valid = ValidateRange(high, low);
         }
         m_state_store->SetPMORRange(m_symbol, range);
      }
   }
   // Lock range when window is closed
   else if(now >= end_time)
   {
      datetime range_end = (session == SESSION_LONDON) ? range.london_end : range.ny_end;
      if(range_end == 0 || range_end < end_time)
      {
         double high = 0.0, low = 0.0;
         if(GetHighLowBetweenTimes(start_time, end_time, high, low))
         {
            if(session == SESSION_LONDON)
            {
               range.london_start = start_time;
               range.london_end = end_time;
               range.london_high = high;
               range.london_low = low;
               range.london_valid = ValidateRange(high, low);
            }
            else
            {
               range.ny_start = start_time;
               range.ny_end = end_time;
               range.ny_high = high;
               range.ny_low = low;
               range.ny_valid = ValidateRange(high, low);
            }
            m_state_store->SetPMORRange(m_symbol, range);
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Evaluate PMOR Continuation Breakout Strategy                     |
//+------------------------------------------------------------------+
bool CIML_PMOR_Engine::EvaluateContinuationBreakout(SignalCandidate &candidate, CIML_VWAP_Module* vwap_module)
{
   if(m_status != IML_STATUS_READY) return false;
   if(m_session_engine == NULL || m_state_store == NULL) return false;

   // 1. PMOR range is locked.
   if(!IsRangeLocked()) return false;
   
   // 2. Execution window is open.
   if(!IsExecutionWindowOpen()) return false;

   PMORRange range;
   if(!GetPMORRange(range)) return false;

   SessionType session = GetCurrentSymbolSession();
   if(session == SESSION_NONE) return false;
   
   bool is_valid = (session == SESSION_LONDON) ? range.london_valid : range.ny_valid;
   if(!is_valid) return false;
   
   double pmor_high = GetPMORHigh();
   double pmor_low = GetPMORLow();
   if(pmor_high <= 0.0 || pmor_low <= 0.0) return false;
   
   // Get recent bars (bar 1 for confirmation, bar 0 for current tick/spread)
   MqlRates rates[];
   if(CopyRates(m_symbol, m_timeframe, 0, 2, rates) <= 0) return false;
   
   double current_bid = SymbolInfoDouble(m_symbol, SYMBOL_BID);
   double current_ask = SymbolInfoDouble(m_symbol, SYMBOL_ASK);
   double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   
   // Confirmation candle (Index 0 is oldest, Index 1 is current in standard ordering if timeframe is used normally.
   // Wait, CopyRates with start_pos=0, count=2 returns rates[0]=oldest, rates[1]=current. 
   // Actually, CopyRates array is ordered from oldest to newest by default. rates[0] is the completed candle, rates[1] is the forming one.
   // Wait, if it's start_pos=0, start_pos is from the CURRENT bar backwards.
   // MQL5 CopyRates(symbol, tf, start_pos, count, rates) 
   // For start_pos=0, count=2 -> rates[0] is bar 1 (completed), rates[1] is bar 0 (current).
   double close1 = rates[0].close;
   double open1 = rates[0].open;
   double high1 = rates[0].high;
   double low1 = rates[0].low;
   
   // 5. Breakout candle body is strong relative to candle range
   double candle_range = high1 - low1;
   if(candle_range == 0.0) return false;
   double candle_body = MathAbs(close1 - open1);
   bool is_strong_body = (candle_body / candle_range) > 0.5;
   
   // 7. Spread is acceptable
   double spread_points = (current_ask - current_bid) / point;
   if(spread_points > 30.0) return false; // Arbitrary max spread 30 points

   // VWAP check
   VWAPSnapshot vwap_snap;
   bool has_vwap = false;
   if(vwap_module != NULL && vwap_module->GetStatus() == IML_STATUS_READY)
   {
      has_vwap = vwap_module->GetSnapshot(vwap_snap);
   }
   
   datetime now = TimeCurrent();
   
   // --- LONG CONDITION ---
   // 3 & 4. Break & close above PMOR high
   if(close1 > pmor_high && open1 <= pmor_high)
   {
      // Trade frequency check: Only one per session
      if(m_last_long_signal_time > 0)
      {
         datetime session_start = (session == SESSION_LONDON) ? range.london_start : range.ny_start;
         if(m_last_long_signal_time >= session_start) return false;
      }
      
      if(!is_strong_body) return false;
      
      // 6. Breakout distance is not excessively stretched
      double breakout_dist = (close1 - pmor_high) / point;
      if(breakout_dist > m_max_width_points * 0.25) return false; // Not too far from PMOR high
      
      // 8. VWAP condition
      if(has_vwap)
      {
         // If price is below VWAP, it should at least have positive slope
         if(!vwap_snap.is_above_vwap && vwap_snap.slope < 0) return false;
      }
      
      // 9. Stop loss logically below breakout structure or PMOR high
      // Safe stop below the breakout candle low
      double sl = low1 - (5.0 * point);
      
      // If the candle was very large, or stop is too far, clamp it or use PMOR Midpoint
      double pmor_mid = GetPMORMidpoint();
      if(sl < pmor_mid) sl = pmor_mid; // Max risk is midpoint
      
      double risk = current_ask - sl;
      if(risk <= 0) return false;
      
      // 10. Reward to risk
      double tp1 = current_ask + (risk * m_tp1_r);
      double tp2 = current_ask + (risk * m_tp2_r);
      
      ZeroMemory(candidate);
      candidate.engineId = ENGINE_PMOR;
      candidate.strategyId = PMOR_CONTINUATION_BREAKOUT;
      candidate.direction = DIR_LONG;
      candidate.entryPrice = current_ask;
      candidate.stopLoss = sl;
      candidate.takeProfit1 = tp1;
      candidate.takeProfit2 = tp2;
      candidate.confidence = 80;
      candidate.reason = "PMOR Breakout Long (Acceptance Above High)";
      
      m_last_long_signal_time = now;
      return true;
   }
   
   // --- SHORT CONDITION ---
   // 3 & 4. Break & close below PMOR low
   if(close1 < pmor_low && open1 >= pmor_low)
   {
      // Trade frequency check
      if(m_last_short_signal_time > 0)
      {
         datetime session_start = (session == SESSION_LONDON) ? range.london_start : range.ny_start;
         if(m_last_short_signal_time >= session_start) return false;
      }
      
      if(!is_strong_body) return false;
      
      // 6. Breakout distance is not excessively stretched
      double breakout_dist = (pmor_low - close1) / point;
      if(breakout_dist > m_max_width_points * 0.25) return false;
      
      // 8. VWAP condition
      if(has_vwap)
      {
         if(vwap_snap.is_above_vwap && vwap_snap.slope > 0) return false;
      }
      
      // 9. Stop loss logically above breakout structure or PMOR low
      double sl = high1 + (5.0 * point);
      
      double pmor_mid = GetPMORMidpoint();
      if(sl > pmor_mid) sl = pmor_mid; // Max risk is midpoint
      
      double risk = sl - current_bid;
      if(risk <= 0) return false;
      
      // 10. Reward to risk
      double tp1 = current_bid - (risk * m_tp1_r);
      double tp2 = current_bid - (risk * m_tp2_r);
      
      ZeroMemory(candidate);
      candidate.engineId = ENGINE_PMOR;
      candidate.strategyId = PMOR_CONTINUATION_BREAKOUT;
      candidate.direction = DIR_SHORT;
      candidate.entryPrice = current_bid;
      candidate.stopLoss = sl;
      candidate.takeProfit1 = tp1;
      candidate.takeProfit2 = tp2;
      candidate.confidence = 80;
      candidate.reason = "PMOR Breakout Short (Acceptance Below Low)";
      
      m_last_short_signal_time = now;
      return true;
   }

   return false;
}

//+------------------------------------------------------------------+
//| Get details of the breakout leg for exhaustion reversal          |
//+------------------------------------------------------------------+
bool CIML_PMOR_Engine::GetBreakoutLegStats(int breakout_direction, double &origin, double &extreme, double &size, double &midpoint)
{
   PMORRange range;
   if(!GetPMORRange(range)) return false;
   
   origin = (breakout_direction == DIR_LONG) ? GetPMORHigh() : GetPMORLow();
   if(origin <= 0) return false;
   
   SessionType session = GetCurrentSymbolSession();
   datetime start_time = (session == SESSION_LONDON) ? range.london_end : range.ny_end;
   if(start_time == 0) return false;
   
   MqlRates rates[];
   int copied = CopyRates(m_symbol, m_timeframe, start_time, TimeCurrent(), rates);
   if(copied <= 0) return false;
   
   extreme = rates[0].close;
   for(int i = 0; i < copied; i++)
   {
      if(breakout_direction == DIR_LONG && rates[i].high > extreme) extreme = rates[i].high;
      if(breakout_direction == DIR_SHORT && rates[i].low < extreme) extreme = rates[i].low;
   }
   
   size = MathAbs(extreme - origin);
   midpoint = (origin + extreme) / 2.0;
   
   return true;
}

//+------------------------------------------------------------------+
//| Calculate exhaustion score                                       |
//+------------------------------------------------------------------+
double CIML_PMOR_Engine::GetExhaustionScore(int breakout_direction)
{
   MqlRates rates[];
   if(CopyRates(m_symbol, m_timeframe, 0, 3, rates) <= 0) return 0.0;
   
   double score = 0.0;
   double range0 = rates[0].high - rates[0].low;
   double range1 = rates[1].high - rates[1].low;
   double body1 = MathAbs(rates[1].close - rates[1].open);
   
   // Shrinking candle bodies
   if(body1 < (range1 * 0.4)) score += 30.0;
   
   // Wick rejection
   if(breakout_direction == DIR_LONG)
   {
      double upper_wick = rates[1].high - MathMax(rates[1].open, rates[1].close);
      if(upper_wick > (range1 * 0.5)) score += 40.0;
   }
   else
   {
      double lower_wick = MathMin(rates[1].open, rates[1].close) - rates[1].low;
      if(lower_wick > (range1 * 0.5)) score += 40.0;
   }
   
   return score;
}

//+------------------------------------------------------------------+
//| Calculate reversal trigger score                                 |
//+------------------------------------------------------------------+
double CIML_PMOR_Engine::GetReversalTriggerScore(int breakout_direction)
{
   MqlRates rates[];
   if(CopyRates(m_symbol, m_timeframe, 0, 3, rates) <= 0) return 0.0;
   
   double score = 0.0;
   double body1 = rates[1].close - rates[1].open;
   
   // Breakout direction is the origin direction. Reversal is opposite.
   if(breakout_direction == DIR_LONG) // Reversal is SHORT
   {
      if(body1 < 0) score += 30.0; // Bearish rejection candle
      if(rates[1].close < rates[2].low) score += 40.0; // Close below short-term structure
   }
   else // Reversal is LONG
   {
      if(body1 > 0) score += 30.0; // Bullish rejection candle
      if(rates[1].close > rates[2].high) score += 40.0; // Close above short-term structure
   }
   
   return score;
}

//+------------------------------------------------------------------+
//| Calculate VWAP deviation score                                   |
//+------------------------------------------------------------------+
double CIML_PMOR_Engine::GetVWAPDeviationScore(CIML_VWAP_Module* vwap_module)
{
   if(vwap_module == NULL || vwap_module->GetStatus() != IML_STATUS_READY) return 0.0;
   
   VWAPSnapshot snap;
   if(!vwap_module->GetSnapshot(snap)) return 0.0;
   
   // If price is far from VWAP, it tends to mean-revert
   if(MathAbs(snap.distance_atr) > 2.0) return 50.0;
   if(MathAbs(snap.distance_atr) > 1.0) return 25.0;
   
   return 0.0;
}

//+------------------------------------------------------------------+
//| Evaluate PMOR Exhaustion Reversal Strategy                       |
//+------------------------------------------------------------------+
bool CIML_PMOR_Engine::EvaluateExhaustionReversal(SignalCandidate &candidate, CIML_VWAP_Module* vwap_module)
{
   if(m_status != IML_STATUS_READY) return false;
   if(m_session_engine == NULL || m_state_store == NULL) return false;

   // 1. PMOR range is locked.
   if(!IsRangeLocked()) return false;
   
   // 2. Execution window is open.
   if(!IsExecutionWindowOpen()) return false;
   
   double pmor_high = GetPMORHigh();
   double pmor_low = GetPMORLow();
   if(pmor_high <= 0.0 || pmor_low <= 0.0) return false;

   double current_bid = SymbolInfoDouble(m_symbol, SYMBOL_BID);
   double current_ask = SymbolInfoDouble(m_symbol, SYMBOL_ASK);
   double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   
   MqlRates rates[];
   if(CopyRates(m_symbol, m_timeframe, 0, 2, rates) <= 0) return false;
   double current_close = rates[0].close;
   
   // Evaluate LONG Reversal (from short breakout)
   if(current_close < pmor_low)
   {
      double origin, extreme, size, midpoint;
      if(GetBreakoutLegStats(DIR_SHORT, origin, extreme, size, midpoint))
      {
         // 3. Meaningful expansion (e.g. > 50 points)
         if(size > 50.0 * point)
         {
            double ex_score = GetExhaustionScore(DIR_SHORT);
            double rev_score = GetReversalTriggerScore(DIR_SHORT);
            double vwap_score = GetVWAPDeviationScore(vwap_module);
            
            if(ex_score + rev_score + vwap_score > 70.0) // Arbitrary threshold
            {
               double sl = extreme - (5.0 * point); // Below exhaustion low
               double risk = current_ask - sl;
               if(risk > 0)
               {
                  double tp1 = midpoint; // 50% retracement
                  double tp2 = origin;   // PMOR low
                  
                  // Ensure minimum R/R
                  if((tp1 - current_ask) / risk >= 1.0)
                  {
                     ZeroMemory(candidate);
                     candidate.engineId = ENGINE_PMOR;
                     candidate.strategyId = PMOR_EXHAUSTION_REVERSAL;
                     candidate.direction = DIR_LONG;
                     candidate.entryPrice = current_ask;
                     candidate.stopLoss = sl;
                     candidate.takeProfit1 = tp1;
                     candidate.takeProfit2 = tp2;
                     candidate.confidence = (int)MathMin(100.0, ex_score + rev_score + vwap_score);
                     candidate.reason = "PMOR downside breakout exhausted; bullish reversal candidate toward 50% retracement and PMOR origin.";
                     return true;
                  }
               }
            }
         }
      }
   }
   
   // Evaluate SHORT Reversal (from long breakout)
   if(current_close > pmor_high)
   {
      double origin, extreme, size, midpoint;
      if(GetBreakoutLegStats(DIR_LONG, origin, extreme, size, midpoint))
      {
         if(size > 50.0 * point)
         {
            double ex_score = GetExhaustionScore(DIR_LONG);
            double rev_score = GetReversalTriggerScore(DIR_LONG);
            double vwap_score = GetVWAPDeviationScore(vwap_module);
            
            if(ex_score + rev_score + vwap_score > 70.0)
            {
               double sl = extreme + (5.0 * point); // Above exhaustion high
               double risk = sl - current_bid;
               if(risk > 0)
               {
                  double tp1 = midpoint; // 50% retracement
                  double tp2 = origin;   // PMOR high
                  
                  if((current_bid - tp1) / risk >= 1.0)
                  {
                     ZeroMemory(candidate);
                     candidate.engineId = ENGINE_PMOR;
                     candidate.strategyId = PMOR_EXHAUSTION_REVERSAL;
                     candidate.direction = DIR_SHORT;
                     candidate.entryPrice = current_bid;
                     candidate.stopLoss = sl;
                     candidate.takeProfit1 = tp1;
                     candidate.takeProfit2 = tp2;
                     candidate.confidence = (int)MathMin(100.0, ex_score + rev_score + vwap_score);
                     candidate.reason = "PMOR upside breakout exhausted; bearish reversal candidate toward 50% retracement and PMOR origin.";
                     return true;
                  }
               }
            }
         }
      }
   }

   return false;
}

#endif // IML_PMOR_ENGINE_MQH
