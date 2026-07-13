//+------------------------------------------------------------------+
//|                                             IML_AMD_Engine.mqh   |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_AMD_ENGINE_MQH
#define IML_AMD_ENGINE_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"
#include "../Market/IML_VWAP_Module.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_AMD_Engine                                            |
//| Accumulation, Manipulation, Distribution evaluation engine.      |
//+------------------------------------------------------------------+
class CIML_AMD_Engine
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   string                 m_symbol;
   ENUM_TIMEFRAMES        m_timeframe;
   
   // Settings
   int                    m_lookback_period;
   double                 m_tp1_r;
   double                 m_tp2_r;

   // Helpers for calculations
   double                 GetPriceVolumeCoherence(int direction);
   double                 GetStopHuntIndex(int direction, double &sweep_level);
   double                 GetWickDominanceScore(int direction);
   double                 GetVolumeWeightedBias();
   bool                   CheckVWAPCondition(int direction, CIML_VWAP_Module* vwap_module);
   bool                   CheckDisplacement(int direction);
   bool                   CheckStructureShift(int direction);

public:
   CIML_AMD_Engine();
  ~CIML_AMD_Engine();

   bool     Initialize(string symbol, ENUM_TIMEFRAMES tf = PERIOD_M15);
   void     Deinitialize();

   // Strategy evaluation
   bool     EvaluateAMD(SignalCandidate &candidate, CIML_VWAP_Module* vwap_module = NULL);

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_AMD_Engine::CIML_AMD_Engine() : m_status(IML_STATUS_UNINITIALIZED),
                                     m_symbol(""),
                                     m_timeframe(PERIOD_M15),
                                     m_lookback_period(20),
                                     m_tp1_r(2.0),
                                     m_tp2_r(4.0)
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_AMD_Engine::~CIML_AMD_Engine()
{
   Deinitialize();
}

//+------------------------------------------------------------------+
//| Initialize module                                                |
//+------------------------------------------------------------------+
bool CIML_AMD_Engine::Initialize(string symbol, ENUM_TIMEFRAMES tf = PERIOD_M15)
{
   m_status = IML_STATUS_INITIALIZING;
   m_symbol = symbol;
   m_timeframe = tf;

   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Deinitialize module                                              |
//+------------------------------------------------------------------+
void CIML_AMD_Engine::Deinitialize()
{
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Calculate Price-Volume Coherence Score                           |
//+------------------------------------------------------------------+
double CIML_AMD_Engine::GetPriceVolumeCoherence(int direction)
{
   // direction: DIR_LONG means we want bullish coherence (accumulation)
   // direction: DIR_SHORT means we want bearish coherence (distribution)
   
   MqlRates rates[];
   if(CopyRates(m_symbol, m_timeframe, 1, 5, rates) <= 0) return 0.0;
   
   double score = 0.0;
   for(int i = 0; i < 5; i++)
   {
      double body = rates[i].close - rates[i].open;
      double vol = (double)rates[i].tick_volume;
      if(rates[i].real_volume > 0) vol = (double)rates[i].real_volume;
      
      if(direction == DIR_LONG)
      {
         if(body > 0 && vol > 0) score += 10.0; // Buying volume
         if(body < 0 && vol < 0) score += 5.0;  // Weak selling volume
      }
      else
      {
         if(body < 0 && vol > 0) score += 10.0; // Selling volume
         if(body > 0 && vol < 0) score += 5.0;  // Weak buying volume
      }
   }
   return score;
}

//+------------------------------------------------------------------+
//| Calculate Stop Hunt Index                                        |
//+------------------------------------------------------------------+
double CIML_AMD_Engine::GetStopHuntIndex(int direction, double &sweep_level)
{
   MqlRates rates[];
   // Look back to find a swing high/low that was swept
   if(CopyRates(m_symbol, m_timeframe, 1, m_lookback_period, rates) <= 0) return 0.0;
   
   double score = 0.0;
   sweep_level = 0.0;
   
   if(direction == DIR_LONG)
   {
      // Find a recent low that was broken but rejected
      double min_low = rates[0].low;
      int min_idx = 0;
      for(int i = 1; i < m_lookback_period - 3; i++) // Leave some recent bars for the sweep
      {
         if(rates[i].low < min_low)
         {
            min_low = rates[i].low;
            min_idx = i;
         }
      }
      
      // Check if any recent bar (after the found low) swept below it and rejected
      for(int j = min_idx + 1; j < m_lookback_period; j++)
      {
         if(rates[j].low < min_low && rates[j].close > min_low)
         {
            score += 50.0; // Swept and rejected
            sweep_level = min_low;
         }
      }
   }
   else
   {
      double max_high = rates[0].high;
      int max_idx = 0;
      for(int i = 1; i < m_lookback_period - 3; i++)
      {
         if(rates[i].high > max_high)
         {
            max_high = rates[i].high;
            max_idx = i;
         }
      }
      
      for(int j = max_idx + 1; j < m_lookback_period; j++)
      {
         if(rates[j].high > max_high && rates[j].close < max_high)
         {
            score += 50.0;
            sweep_level = max_high;
         }
      }
   }
   
   return score;
}

//+------------------------------------------------------------------+
//| Calculate Wick Dominance Score                                   |
//+------------------------------------------------------------------+
double CIML_AMD_Engine::GetWickDominanceScore(int direction)
{
   MqlRates rates[];
   if(CopyRates(m_symbol, m_timeframe, 1, 3, rates) <= 0) return 0.0;
   
   double score = 0.0;
   for(int i = 0; i < 3; i++)
   {
      double range = rates[i].high - rates[i].low;
      if(range == 0) continue;
      
      if(direction == DIR_LONG)
      {
         double lower_wick = MathMin(rates[i].open, rates[i].close) - rates[i].low;
         if((lower_wick / range) > 0.5) score += 20.0;
      }
      else
      {
         double upper_wick = rates[i].high - MathMax(rates[i].open, rates[i].close);
         if((upper_wick / range) > 0.5) score += 20.0;
      }
   }
   return score;
}

//+------------------------------------------------------------------+
//| Check VWAP Reclaim/Rejection                                     |
//+------------------------------------------------------------------+
bool CIML_AMD_Engine::CheckVWAPCondition(int direction, CIML_VWAP_Module* vwap_module)
{
   if(vwap_module == NULL || vwap_module->GetStatus() != IML_STATUS_READY) return false; // If no VWAP, we can't confirm this specific confluence, but we might allow AMD without it or require it. Let's say it's highly preferred.
   
   VWAPSnapshot snap;
   if(!vwap_module->GetSnapshot(snap)) return false;
   
   if(direction == DIR_LONG)
   {
      // Bullish AMD wants price to be above VWAP or just reclaimed it
      if(snap.is_above_vwap || snap.is_reclaim) return true;
   }
   else
   {
      // Bearish AMD wants price to be below VWAP or just rejected it
      if(!snap.is_above_vwap || snap.is_rejection) return true;
   }
   
   return false;
}

//+------------------------------------------------------------------+
//| Check Displacement (Strong Move)                                 |
//+------------------------------------------------------------------+
bool CIML_AMD_Engine::CheckDisplacement(int direction)
{
   MqlRates rates[];
   if(CopyRates(m_symbol, m_timeframe, 1, 2, rates) <= 0) return false;
   
   double range0 = rates[0].high - rates[0].low;
   double range1 = rates[1].high - rates[1].low;
   
   // Displacement usually means a large candle in the intended direction
   if(direction == DIR_LONG)
   {
      double body = rates[1].close - rates[1].open;
      if(body > 0 && body > (range0 * 1.5)) return true; // Strong up candle compared to previous
   }
   else
   {
      double body = rates[1].open - rates[1].close; // Down candle
      if(body > 0 && body > (range0 * 1.5)) return true;
   }
   
   return false;
}

//+------------------------------------------------------------------+
//| Check Structure Shift (MSS - Market Structure Shift)             |
//+------------------------------------------------------------------+
bool CIML_AMD_Engine::CheckStructureShift(int direction)
{
   MqlRates rates[];
   if(CopyRates(m_symbol, m_timeframe, 1, 5, rates) <= 0) return false;
   
   if(direction == DIR_LONG)
   {
      // Check if recent close is higher than a previous high
      double prev_high = rates[0].high;
      if(rates[1].close > prev_high || rates[2].close > prev_high || rates[3].close > prev_high) return true;
   }
   else
   {
      // Check if recent close is lower than a previous low
      double prev_low = rates[0].low;
      if(rates[1].close < prev_low || rates[2].close < prev_low || rates[3].close < prev_low) return true;
   }
   
   return false;
}

//+------------------------------------------------------------------+
//| Evaluate AMD Strategy                                            |
//+------------------------------------------------------------------+
bool CIML_AMD_Engine::EvaluateAMD(SignalCandidate &candidate, CIML_VWAP_Module* vwap_module)
{
   if(m_status != IML_STATUS_READY) return false;
   
   double current_bid = SymbolInfoDouble(m_symbol, SYMBOL_BID);
   double current_ask = SymbolInfoDouble(m_symbol, SYMBOL_ASK);
   double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   
   // ----------------- LONG AMD (Bullish) -----------------
   double sweep_low = 0.0;
   double sh_score_long = GetStopHuntIndex(DIR_LONG, sweep_low);
   
   if(sh_score_long > 0) // We have manipulation (sweep low)
   {
      double pv_score = GetPriceVolumeCoherence(DIR_LONG);
      double wick_score = GetWickDominanceScore(DIR_LONG);
      
      bool has_displacement = CheckDisplacement(DIR_LONG);
      bool has_mss = CheckStructureShift(DIR_LONG);
      bool has_vwap_confluence = CheckVWAPCondition(DIR_LONG, vwap_module);
      
      // Expansion/Distribution confirmation
      if(has_displacement || has_mss || has_vwap_confluence)
      {
         double total_score = sh_score_long + pv_score + wick_score;
         if(has_displacement) total_score += 20.0;
         if(has_mss) total_score += 20.0;
         if(has_vwap_confluence) total_score += 20.0;
         
         if(total_score > 80.0) // Threshold
         {
            // Stop loss below the swept low
            double sl = sweep_low - (5.0 * point);
            double risk = current_ask - sl;
            
            if(risk > 0)
            {
               double tp1 = current_ask + (risk * m_tp1_r);
               double tp2 = current_ask + (risk * m_tp2_r);
               
               ZeroMemory(candidate);
               candidate.engineId = ENGINE_AMD;
               candidate.strategyId = AMD_ACCUMULATION_MANIPULATION_DISTRIBUTION;
               candidate.direction = DIR_LONG;
               candidate.entryPrice = current_ask;
               candidate.stopLoss = sl;
               candidate.takeProfit1 = tp1;
               candidate.takeProfit2 = tp2;
               candidate.confidence = (int)MathMin(100.0, total_score);
               candidate.rawScore = total_score;
               candidate.reason = "Bullish AMD: Manipulation below swing low with subsequent displacement and structural shift.";
               return true;
            }
         }
      }
   }
   
   // ----------------- SHORT AMD (Bearish) -----------------
   double sweep_high = 0.0;
   double sh_score_short = GetStopHuntIndex(DIR_SHORT, sweep_high);
   
   if(sh_score_short > 0) // We have manipulation (sweep high)
   {
      double pv_score = GetPriceVolumeCoherence(DIR_SHORT);
      double wick_score = GetWickDominanceScore(DIR_SHORT);
      
      bool has_displacement = CheckDisplacement(DIR_SHORT);
      bool has_mss = CheckStructureShift(DIR_SHORT);
      bool has_vwap_confluence = CheckVWAPCondition(DIR_SHORT, vwap_module);
      
      if(has_displacement || has_mss || has_vwap_confluence)
      {
         double total_score = sh_score_short + pv_score + wick_score;
         if(has_displacement) total_score += 20.0;
         if(has_mss) total_score += 20.0;
         if(has_vwap_confluence) total_score += 20.0;
         
         if(total_score > 80.0)
         {
            double sl = sweep_high + (5.0 * point);
            double risk = sl - current_bid;
            
            if(risk > 0)
            {
               double tp1 = current_bid - (risk * m_tp1_r);
               double tp2 = current_bid - (risk * m_tp2_r);
               
               ZeroMemory(candidate);
               candidate.engineId = ENGINE_AMD;
               candidate.strategyId = AMD_ACCUMULATION_MANIPULATION_DISTRIBUTION;
               candidate.direction = DIR_SHORT;
               candidate.entryPrice = current_bid;
               candidate.stopLoss = sl;
               candidate.takeProfit1 = tp1;
               candidate.takeProfit2 = tp2;
               candidate.confidence = (int)MathMin(100.0, total_score);
               candidate.rawScore = total_score;
               candidate.reason = "Bearish AMD: Manipulation above swing high with subsequent displacement and structural shift.";
               return true;
            }
         }
      }
   }
   
   return false;
}

#endif // IML_AMD_ENGINE_MQH
