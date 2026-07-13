//+------------------------------------------------------------------+
//|                                             IML_SAE_Engine.mqh   |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_SAE_ENGINE_MQH
#define IML_SAE_ENGINE_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"
#include "../Market/IML_VWAP_Module.mqh"
#include "IML_TMV_Engine.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_SAE_Engine                                            |
//| Statistical Anomaly and Edge evaluation engine.                  |
//+------------------------------------------------------------------+
class CIML_SAE_Engine
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   string                 m_symbol;
   ENUM_TIMEFRAMES        m_timeframe;
   
   // Settings
   int                    m_lookback_period;
   double                 m_zscore_threshold;
   double                 m_atr_spike_threshold;
   double                 m_tp1_r;
   double                 m_tp2_r;
   
   int                    m_atr_handle;

   // Helpers
   bool                   GetReturnDistribution(double &zscore, double &mean, double &std_dev);
   bool                   CheckExcessVolatility(double &atr_ratio);
   double                 CalculateAutocorrelation(int lag);
   bool                   IsTrendDominant(CIML_TMV_Engine* tmv_engine);

public:
   CIML_SAE_Engine();
  ~CIML_SAE_Engine();

   bool     Initialize(string symbol, ENUM_TIMEFRAMES tf = PERIOD_M15);
   void     Deinitialize();

   bool     EvaluateSAE(SignalCandidate &candidate, CIML_VWAP_Module* vwap_module = NULL, CIML_TMV_Engine* tmv_engine = NULL);

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_SAE_Engine::CIML_SAE_Engine() : m_status(IML_STATUS_UNINITIALIZED),
                                     m_symbol(""),
                                     m_timeframe(PERIOD_M15),
                                     m_lookback_period(50),
                                     m_zscore_threshold(2.5),
                                     m_atr_spike_threshold(1.5),
                                     m_tp1_r(1.0),
                                     m_tp2_r(2.0),
                                     m_atr_handle(INVALID_HANDLE)
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_SAE_Engine::~CIML_SAE_Engine()
{
   Deinitialize();
}

//+------------------------------------------------------------------+
//| Initialize module                                                |
//+------------------------------------------------------------------+
bool CIML_SAE_Engine::Initialize(string symbol, ENUM_TIMEFRAMES tf = PERIOD_M15)
{
   m_status = IML_STATUS_INITIALIZING;
   m_symbol = symbol;
   m_timeframe = tf;

   m_atr_handle = iATR(m_symbol, m_timeframe, 14);
   if(m_atr_handle == INVALID_HANDLE)
   {
      m_status = IML_STATUS_FAILED;
      return false;
   }

   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Deinitialize module                                              |
//+------------------------------------------------------------------+
void CIML_SAE_Engine::Deinitialize()
{
   if(m_atr_handle != INVALID_HANDLE)
   {
      IndicatorRelease(m_atr_handle);
      m_atr_handle = INVALID_HANDLE;
   }
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Return Distribution Anomaly                                      |
//+------------------------------------------------------------------+
bool CIML_SAE_Engine::GetReturnDistribution(double &zscore, double &mean, double &std_dev)
{
   MqlRates rates[];
   if(CopyRates(m_symbol, m_timeframe, 0, m_lookback_period + 1, rates) <= 0) return false;
   
   double returns[];
   ArrayResize(returns, m_lookback_period);
   
   double sum = 0.0;
   for(int i = 0; i < m_lookback_period; i++)
   {
      if(rates[i].close == 0) return false;
      returns[i] = (rates[i+1].close - rates[i].close) / rates[i].close;
      sum += returns[i];
   }
   
   mean = sum / m_lookback_period;
   
   double sq_sum = 0.0;
   for(int i = 0; i < m_lookback_period; i++)
   {
      sq_sum += MathPow(returns[i] - mean, 2);
   }
   
   std_dev = MathSqrt(sq_sum / m_lookback_period);
   
   if(std_dev == 0) return false;
   
   double current_return = (rates[m_lookback_period].close - rates[m_lookback_period-1].close) / rates[m_lookback_period-1].close;
   zscore = (current_return - mean) / std_dev;
   
   return true;
}

//+------------------------------------------------------------------+
//| Excess volatility event                                          |
//+------------------------------------------------------------------+
bool CIML_SAE_Engine::CheckExcessVolatility(double &atr_ratio)
{
   if(m_atr_handle == INVALID_HANDLE) return false;
   
   double atr_buffer[];
   int lookback = 20;
   if(CopyBuffer(m_atr_handle, 0, 0, lookback, atr_buffer) <= 0) return false;
   
   double current_atr = atr_buffer[lookback - 1];
   double sum = 0.0;
   for(int i = 0; i < lookback; i++)
   {
      sum += atr_buffer[i];
   }
   double mean_atr = sum / lookback;
   
   if(mean_atr == 0) return false;
   atr_ratio = current_atr / mean_atr;
   
   return true;
}

//+------------------------------------------------------------------+
//| Autocorrelation tendency                                         |
//+------------------------------------------------------------------+
double CIML_SAE_Engine::CalculateAutocorrelation(int lag)
{
   MqlRates rates[];
   if(CopyRates(m_symbol, m_timeframe, 0, m_lookback_period + lag + 1, rates) <= 0) return 0.0;
   
   double returns[];
   int num_returns = m_lookback_period + lag;
   ArrayResize(returns, num_returns);
   
   double sum = 0.0;
   for(int i = 0; i < num_returns; i++)
   {
      returns[i] = (rates[i+1].close - rates[i].close) / rates[i].close;
      sum += returns[i];
   }
   double mean = sum / num_returns;
   
   double cov = 0.0;
   double var = 0.0;
   
   for(int i = 0; i < num_returns - lag; i++)
   {
      cov += (returns[i] - mean) * (returns[i+lag] - mean);
   }
   for(int i = 0; i < num_returns; i++)
   {
      var += MathPow(returns[i] - mean, 2);
   }
   
   if(var == 0) return 0.0;
   return cov / var; // Simplified approx of lag-k autocorrelation
}

//+------------------------------------------------------------------+
//| Trend-regime block                                               |
//+------------------------------------------------------------------+
bool CIML_SAE_Engine::IsTrendDominant(CIML_TMV_Engine* tmv_engine)
{
   if(tmv_engine == NULL || tmv_engine->GetStatus() != IML_STATUS_READY) return false;
   
   // If TMV gives a strong signal, we don't want to fade it
   ENUM_IML_TRADE_DIRECTION dir = tmv_engine->EvaluateSignal();
   if(dir != IML_DIRECTION_NEUTRAL) return true;
   
   return false;
}

//+------------------------------------------------------------------+
//| Evaluate SAE Strategy                                            |
//+------------------------------------------------------------------+
bool CIML_SAE_Engine::EvaluateSAE(SignalCandidate &candidate, CIML_VWAP_Module* vwap_module, CIML_TMV_Engine* tmv_engine)
{
   if(m_status != IML_STATUS_READY) return false;
   
   // 7. Trend-regime block: Don't aggressively fade strong clean trends
   if(IsTrendDominant(tmv_engine)) return false;
   
   // 1. & 2. Return Distribution Anomaly & Z-Score
   double zscore, mean, std_dev;
   if(!GetReturnDistribution(zscore, mean, std_dev)) return false;
   
   // We need a significant anomaly
   if(MathAbs(zscore) < m_zscore_threshold) return false;
   
   // 3. Excess volatility event
   double atr_ratio;
   if(!CheckExcessVolatility(atr_ratio)) return false;
   
   // If volatility is too chaotic (spiking too hard), wait for structure. 
   if(atr_ratio > 3.0) return false; // Too chaotic
   
   // 4. Autocorrelation tendency (Lag 1)
   double autocorr = CalculateAutocorrelation(1);
   
   // 5. VWAP deviation
   VWAPSnapshot snap;
   bool has_vwap = false;
   if(vwap_module != NULL && vwap_module->GetStatus() == IML_STATUS_READY)
   {
      has_vwap = vwap_module->GetSnapshot(snap);
   }
   
   double current_bid = SymbolInfoDouble(m_symbol, SYMBOL_BID);
   double current_ask = SymbolInfoDouble(m_symbol, SYMBOL_ASK);
   double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   
   MqlRates rates[];
   if(CopyRates(m_symbol, m_timeframe, 0, 1, rates) <= 0) return false;
   
   double confidence_score = 60.0;
   
   // If highly mean-reverting (negative autocorrelation)
   if(autocorr < -0.1) confidence_score += 15.0;
   
   // Positive Z-score means price surged up -> Mean revert DOWN (Short)
   if(zscore > m_zscore_threshold)
   {
      if(has_vwap && snap.distance_atr < 1.5) return false; // Not extended enough from VWAP
      if(has_vwap) confidence_score += MathMin(20.0, snap.distance_atr * 5.0);
      
      if(confidence_score >= 80.0)
      {
         double sl = rates[0].high + (10 * point) + (rates[0].high * std_dev); // SL adjusted by volatility
         double risk = sl - current_bid;
         if(risk > 0)
         {
            ZeroMemory(candidate);
            candidate.engineId = ENGINE_SAE;
            candidate.strategyId = SAE_STATISTICAL_ANOMALY_EDGE;
            candidate.direction = DIR_SHORT;
            candidate.entryPrice = current_bid;
            candidate.stopLoss = sl;
            candidate.takeProfit1 = current_bid - (risk * m_tp1_r);
            candidate.takeProfit2 = current_bid - (risk * m_tp2_r);
            candidate.confidence = (int)MathMin(100.0, confidence_score);
            candidate.rawScore = confidence_score;
            candidate.reason = "SAE Anomaly: Positive Z-score deviation over threshold, mean-reversion short.";
            return true;
         }
      }
   }
   // Negative Z-score means price crashed down -> Mean revert UP (Long)
   else if(zscore < -m_zscore_threshold)
   {
      if(has_vwap && snap.distance_atr > -1.5) return false;
      if(has_vwap) confidence_score += MathMin(20.0, MathAbs(snap.distance_atr) * 5.0);
      
      if(confidence_score >= 80.0)
      {
         double sl = rates[0].low - (10 * point) - (rates[0].low * std_dev);
         double risk = current_ask - sl;
         if(risk > 0)
         {
            ZeroMemory(candidate);
            candidate.engineId = ENGINE_SAE;
            candidate.strategyId = SAE_STATISTICAL_ANOMALY_EDGE;
            candidate.direction = DIR_LONG;
            candidate.entryPrice = current_ask;
            candidate.stopLoss = sl;
            candidate.takeProfit1 = current_ask + (risk * m_tp1_r);
            candidate.takeProfit2 = current_ask + (risk * m_tp2_r);
            candidate.confidence = (int)MathMin(100.0, confidence_score);
            candidate.rawScore = confidence_score;
            candidate.reason = "SAE Anomaly: Negative Z-score deviation under threshold, mean-reversion long.";
            return true;
         }
      }
   }
   
   return false;
}

#endif // IML_SAE_ENGINE_MQH
