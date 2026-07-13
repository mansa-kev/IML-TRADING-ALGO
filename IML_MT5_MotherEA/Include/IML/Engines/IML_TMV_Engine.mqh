//+------------------------------------------------------------------+
//|                                             IML_TMV_Engine.mqh   |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_TMV_ENGINE_MQH
#define IML_TMV_ENGINE_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"
#include "../Market/IML_VWAP_Module.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_TMV_Engine                                            |
//| Trend Momentum / Velocity evaluation engine.                     |
//+------------------------------------------------------------------+
class CIML_TMV_Engine
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   string                 m_symbol;
   ENUM_TIMEFRAMES        m_timeframe;
   
   // Engine settings
   int                    m_fast_ema;
   int                    m_slow_ema;
   int                    m_adx_period;
   int                    m_atr_period;
   int                    m_roc_period;
   
   double                 m_tp1_r;
   double                 m_tp2_r;
   
   // Indicator handles
   int                    m_fast_ema_handle;
   int                    m_slow_ema_handle;
   int                    m_adx_handle;
   int                    m_atr_handle;
   
   // Internal state tracking for slope
   double                 m_prev_fast_ema;

   // Helpers
   bool     GetEMA_Trend(double &fast_val, double &slow_val, double &fast_slope);
   double   GetADX_Strength(double &plus_di, double &minus_di);
   double   GetROC();
   bool     GetVolatilityState(double &atr_current, double &atr_ma);
   int      DetectRegime();

public:
   CIML_TMV_Engine();
  ~CIML_TMV_Engine();

   bool     Initialize(string symbol, ENUM_TIMEFRAMES tf = PERIOD_H1);
   void     Deinitialize();

   // Core evaluation signal (Returns direction BUY, SELL or NEUTRAL)
   ENUM_IML_TRADE_DIRECTION EvaluateSignal();
   
   // Trend Continuation Strategy evaluation
   bool     EvaluateTrendContinuation(SignalCandidate &candidate, CIML_VWAP_Module* vwap_module = NULL);

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_TMV_Engine::CIML_TMV_Engine() : m_status(IML_STATUS_UNINITIALIZED),
                                     m_symbol(""),
                                     m_timeframe(PERIOD_H1),
                                     m_fast_ema(20),
                                     m_slow_ema(50),
                                     m_adx_period(14),
                                     m_atr_period(14),
                                     m_roc_period(10),
                                     m_tp1_r(1.5),
                                     m_tp2_r(3.0),
                                     m_fast_ema_handle(INVALID_HANDLE),
                                     m_slow_ema_handle(INVALID_HANDLE),
                                     m_adx_handle(INVALID_HANDLE),
                                     m_atr_handle(INVALID_HANDLE),
                                     m_prev_fast_ema(0.0)
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_TMV_Engine::~CIML_TMV_Engine()
{
   Deinitialize();
}

//+------------------------------------------------------------------+
//| Initialize TMV Engine settings                                   |
//+------------------------------------------------------------------+
bool CIML_TMV_Engine::Initialize(string symbol, ENUM_TIMEFRAMES tf = PERIOD_H1)
{
   m_status = IML_STATUS_INITIALIZING;
   m_symbol = symbol;
   m_timeframe = tf;

   // Setup handles
   m_fast_ema_handle = iMA(m_symbol, m_timeframe, m_fast_ema, 0, MODE_EMA, PRICE_CLOSE);
   m_slow_ema_handle = iMA(m_symbol, m_timeframe, m_slow_ema, 0, MODE_EMA, PRICE_CLOSE);
   m_adx_handle = iADX(m_symbol, m_timeframe, m_adx_period);
   m_atr_handle = iATR(m_symbol, m_timeframe, m_atr_period);

   if(m_fast_ema_handle == INVALID_HANDLE || m_slow_ema_handle == INVALID_HANDLE || m_adx_handle == INVALID_HANDLE || m_atr_handle == INVALID_HANDLE)
   {
      m_status = IML_STATUS_FAILED;
      return false;
   }

   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Terminate TMV Engine                                             |
//+------------------------------------------------------------------+
void CIML_TMV_Engine::Deinitialize()
{
   if(m_fast_ema_handle != INVALID_HANDLE) { IndicatorRelease(m_fast_ema_handle); m_fast_ema_handle = INVALID_HANDLE; }
   if(m_slow_ema_handle != INVALID_HANDLE) { IndicatorRelease(m_slow_ema_handle); m_slow_ema_handle = INVALID_HANDLE; }
   if(m_adx_handle != INVALID_HANDLE) { IndicatorRelease(m_adx_handle); m_adx_handle = INVALID_HANDLE; }
   if(m_atr_handle != INVALID_HANDLE) { IndicatorRelease(m_atr_handle); m_atr_handle = INVALID_HANDLE; }

   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Evaluates directional trend continuation and momentum velocity   |
//+------------------------------------------------------------------+
ENUM_IML_TRADE_DIRECTION CIML_TMV_Engine::EvaluateSignal()
{
   if(m_status != IML_STATUS_READY)
      return IML_DIRECTION_NEUTRAL;

   double plus_di = 0.0, minus_di = 0.0;
   double adx = GetADX_Strength(plus_di, minus_di);

   // Strong trend check (ADX > 25 indicates structured trend)
   if(adx < 25.0)
   {
      return IML_DIRECTION_NEUTRAL; // Sideways, skip trend follow
   }

   double fast_ema = 0.0, slow_ema = 0.0, fast_slope = 0.0;
   if(!GetEMA_Trend(fast_ema, slow_ema, fast_slope))
   {
      return IML_DIRECTION_NEUTRAL;
   }

   // Trend Direction BUY: Fast EMA > Slow EMA and +DI > -DI
   if(fast_ema > slow_ema && plus_di > minus_di && fast_slope > 0)
   {
      return IML_DIRECTION_BUY;
   }

   // Trend Direction SELL: Fast EMA < Slow EMA and -DI > +DI
   if(fast_ema < slow_ema && minus_di > plus_di && fast_slope < 0)
   {
      return IML_DIRECTION_SELL;
   }

   return IML_DIRECTION_NEUTRAL;
}

//+------------------------------------------------------------------+
//| Retrieves ADX levels                                             |
//+------------------------------------------------------------------+
double CIML_TMV_Engine::GetADX_Strength(double &plus_di, double &minus_di)
{
   if(m_adx_handle == INVALID_HANDLE) return 0.0;

   double main_buffer[1], di_plus[1], di_minus[1];
   if(CopyBuffer(m_adx_handle, 0, 0, 1, main_buffer) <= 0 ||
      CopyBuffer(m_adx_handle, 1, 0, 1, di_plus) <= 0 ||
      CopyBuffer(m_adx_handle, 2, 0, 1, di_minus) <= 0)
   {
      return 0.0;
   }

   plus_di  = di_plus[0];
   minus_di = di_minus[0];

   return main_buffer[0];
}

//+------------------------------------------------------------------+
//| Retrieves EMA trends alignment values and slope                  |
//+------------------------------------------------------------------+
bool CIML_TMV_Engine::GetEMA_Trend(double &fast_val, double &slow_val, double &fast_slope)
{
   if(m_fast_ema_handle == INVALID_HANDLE || m_slow_ema_handle == INVALID_HANDLE) return false;

   double f_val[2], s_val[1];
   if(CopyBuffer(m_fast_ema_handle, 0, 0, 2, f_val) <= 0 ||
      CopyBuffer(m_slow_ema_handle, 0, 0, 1, s_val) <= 0)
   {
      return false;
   }

   fast_val = f_val[1];
   slow_val = s_val[0];
   
   fast_slope = f_val[1] - f_val[0]; // Current - Previous
   
   return true;
}

//+------------------------------------------------------------------+
//| Retrieves Rate of Change (Momentum)                              |
//+------------------------------------------------------------------+
double CIML_TMV_Engine::GetROC()
{
   MqlRates rates[];
   if(CopyRates(m_symbol, m_timeframe, 0, m_roc_period + 1, rates) <= 0) return 0.0;
   
   double current_close = rates[m_roc_period].close;
   double old_close = rates[0].close;
   
   if(old_close == 0) return 0.0;
   
   return ((current_close - old_close) / old_close) * 100.0;
}

//+------------------------------------------------------------------+
//| Retrieves Volatility State                                       |
//+------------------------------------------------------------------+
bool CIML_TMV_Engine::GetVolatilityState(double &atr_current, double &atr_ma)
{
   if(m_atr_handle == INVALID_HANDLE) return false;
   
   double atr_buffer[];
   // Get some history to calculate MA of ATR
   int lookback = 20;
   if(CopyBuffer(m_atr_handle, 0, 0, lookback, atr_buffer) <= 0) return false;
   
   atr_current = atr_buffer[lookback - 1];
   
   double sum = 0;
   for(int i = 0; i < lookback; i++)
   {
      sum += atr_buffer[i];
   }
   atr_ma = sum / lookback;
   
   return true;
}

//+------------------------------------------------------------------+
//| Detects the current market regime                                |
//+------------------------------------------------------------------+
int CIML_TMV_Engine::DetectRegime()
{
   // 1 = Trending Bullish, -1 = Trending Bearish, 0 = Sideways/Choppy
   double plus_di = 0.0, minus_di = 0.0;
   double adx = GetADX_Strength(plus_di, minus_di);
   
   if(adx < 20.0) return 0; // Weak trend, likely sideways/choppy
   
   double fast_val, slow_val, fast_slope;
   if(!GetEMA_Trend(fast_val, slow_val, fast_slope)) return 0;
   
   if(fast_val > slow_val && fast_slope > 0 && plus_di > minus_di) return 1;
   if(fast_val < slow_val && fast_slope < 0 && minus_di > plus_di) return -1;
   
   return 0; // Mixed signals
}

//+------------------------------------------------------------------+
//| Evaluate TMV Trend Continuation Strategy                         |
//+------------------------------------------------------------------+
bool CIML_TMV_Engine::EvaluateTrendContinuation(SignalCandidate &candidate, CIML_VWAP_Module* vwap_module)
{
   if(m_status != IML_STATUS_READY) return false;
   
   // 5. Regime Filter
   int regime = DetectRegime();
   if(regime == 0) return false; // Block in random/compressed regimes
   
   double fast_val, slow_val, fast_slope;
   if(!GetEMA_Trend(fast_val, slow_val, fast_slope)) return false;
   
   // 2. Momentum Confirmation
   double roc = GetROC();
   
   // Block if excessively stretched
   if(MathAbs(roc) > 2.0) return false; // Too extended (2% in timeframe)
   
   // 3. Volatility Expansion
   double atr_current, atr_ma;
   if(!GetVolatilityState(atr_current, atr_ma)) return false;
   
   // Want ATR to be expanding or stable, not shrinking significantly, but not chaotic
   if(atr_current > atr_ma * 2.0) return false; // Chaotic/Excessive stretch
   
   // VWAP alignment
   VWAPSnapshot vwap_snap;
   bool has_vwap = false;
   if(vwap_module != NULL && vwap_module->GetStatus() == IML_STATUS_READY)
   {
      has_vwap = vwap_module->GetSnapshot(vwap_snap);
   }

   double current_bid = SymbolInfoDouble(m_symbol, SYMBOL_BID);
   double current_ask = SymbolInfoDouble(m_symbol, SYMBOL_ASK);
   double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   
   // --- LONG TREND CONTINUATION ---
   if(regime == 1) // Bullish regime
   {
      if(roc < 0) return false; // Momentum must support direction
      
      // 4. VWAP Alignment
      int vwap_confidence = 0;
      if(has_vwap)
      {
         // Price above VWAP or reclaiming
         if(vwap_snap.is_above_vwap || vwap_snap.is_reclaim)
         {
            vwap_confidence = 20;
         }
         else
         {
            return false; // Below VWAP is bearish
         }
         
         if(vwap_snap.distance_atr > 3.0) return false; // Too far extended
      }
      
      // Stop Loss
      // Can be placed below the slow EMA or recent swing
      MqlRates rates[];
      if(CopyRates(m_symbol, m_timeframe, 1, 3, rates) <= 0) return false;
      
      double recent_low = MathMin(rates[0].low, MathMin(rates[1].low, rates[2].low));
      double sl = MathMin(recent_low - (5 * point), slow_val);
      
      double risk = current_ask - sl;
      if(risk <= 0) return false;
      
      double tp1 = current_ask + (risk * m_tp1_r);
      double tp2 = current_ask + (risk * m_tp2_r);
      
      ZeroMemory(candidate);
      candidate.engineId = ENGINE_TMV;
      candidate.strategyId = TMV_TREND_CONTINUATION;
      candidate.direction = DIR_LONG;
      candidate.entryPrice = current_ask;
      candidate.stopLoss = sl;
      candidate.takeProfit1 = tp1;
      candidate.takeProfit2 = tp2;
      candidate.confidence = 60 + vwap_confidence;
      candidate.reason = "TMV Trend Continuation Long (Bullish trend, supporting momentum and volatility).";
      
      return true;
   }
   
   // --- SHORT TREND CONTINUATION ---
   if(regime == -1) // Bearish regime
   {
      if(roc > 0) return false; // Momentum must support direction
      
      // 4. VWAP Alignment
      int vwap_confidence = 0;
      if(has_vwap)
      {
         // Price below VWAP or rejecting
         if(!vwap_snap.is_above_vwap || vwap_snap.is_rejection)
         {
            vwap_confidence = 20;
         }
         else
         {
            return false; // Above VWAP is bullish
         }
         
         if(vwap_snap.distance_atr < -3.0) return false; // Too far extended
      }
      
      // Stop Loss
      MqlRates rates[];
      if(CopyRates(m_symbol, m_timeframe, 1, 3, rates) <= 0) return false;
      
      double recent_high = MathMax(rates[0].high, MathMax(rates[1].high, rates[2].high));
      double sl = MathMax(recent_high + (5 * point), slow_val);
      
      double risk = sl - current_bid;
      if(risk <= 0) return false;
      
      double tp1 = current_bid - (risk * m_tp1_r);
      double tp2 = current_bid - (risk * m_tp2_r);
      
      ZeroMemory(candidate);
      candidate.engineId = ENGINE_TMV;
      candidate.strategyId = TMV_TREND_CONTINUATION;
      candidate.direction = DIR_SHORT;
      candidate.entryPrice = current_bid;
      candidate.stopLoss = sl;
      candidate.takeProfit1 = tp1;
      candidate.takeProfit2 = tp2;
      candidate.confidence = 60 + vwap_confidence;
      candidate.reason = "TMV Trend Continuation Short (Bearish trend, supporting momentum and volatility).";
      
      return true;
   }
   
   return false;
}

#endif // IML_TMV_ENGINE_MQH
