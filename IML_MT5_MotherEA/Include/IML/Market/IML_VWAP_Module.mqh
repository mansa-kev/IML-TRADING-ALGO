//+------------------------------------------------------------------+
//|                                              IML_VWAP_Module.mqh |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_VWAP_MODULE_MQH
#define IML_VWAP_MODULE_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"
#include "../Core/IML_Config.mqh"
#include "IML_SessionEngine.mqh"

enum ENUM_VWAP_ANCHOR
{
   VWAP_ANCHOR_DAILY = 0,
   VWAP_ANCHOR_LONDON = 1,
   VWAP_ANCHOR_NEWYORK = 2
};

class CIML_VWAP_Module
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   string                 m_symbol;
   ENUM_TIMEFRAMES        m_timeframe;
   ENUM_VWAP_ANCHOR       m_anchor;
   
   CIML_Config*           m_config;
   CIML_SessionEngine*    m_session_engine;
   
   int                    m_atr_handle;
   
   double                 m_vwap_value;
   double                 m_prev_vwap_value;
   
   double                 m_std_dev_1;
   double                 m_std_dev_2;
   double                 m_std_dev_3;
   
   VWAPSnapshot           m_snapshot;
   
   datetime               GetAnchorTime(datetime current_time);
   double                 GetATR();

public:
   CIML_VWAP_Module();
  ~CIML_VWAP_Module();

   bool     Initialize(string symbol, CIML_Config* config, CIML_SessionEngine* session, ENUM_VWAP_ANCHOR anchor = VWAP_ANCHOR_DAILY, ENUM_TIMEFRAMES tf = PERIOD_M15);
   void     Deinitialize();

   bool     Update();
   
   bool     GetSnapshot(VWAPSnapshot &snapshot);

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_VWAP_Module::CIML_VWAP_Module() : m_status(IML_STATUS_UNINITIALIZED),
                                       m_symbol(""),
                                       m_timeframe(PERIOD_M15),
                                       m_anchor(VWAP_ANCHOR_DAILY),
                                       m_config(NULL),
                                       m_session_engine(NULL),
                                       m_atr_handle(INVALID_HANDLE),
                                       m_vwap_value(0.0),
                                       m_prev_vwap_value(0.0)
{
   ZeroMemory(m_snapshot);
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_VWAP_Module::~CIML_VWAP_Module()
{
   Deinitialize();
}

//+------------------------------------------------------------------+
//| Initialize module                                                |
//+------------------------------------------------------------------+
bool CIML_VWAP_Module::Initialize(string symbol, CIML_Config* config, CIML_SessionEngine* session, ENUM_VWAP_ANCHOR anchor = VWAP_ANCHOR_DAILY, ENUM_TIMEFRAMES tf = PERIOD_M15)
{
   m_status = IML_STATUS_INITIALIZING;
   m_symbol = symbol;
   m_config = config;
   m_session_engine = session;
   m_anchor = anchor;
   m_timeframe = tf;
   
   m_atr_handle = iATR(m_symbol, m_timeframe, 14);
   if(m_atr_handle == INVALID_HANDLE)
   {
      Print(IML_LOG_PREFIX, " VWAP_ERR: Failed to initialize ATR indicator.");
      m_status = IML_STATUS_FAILED;
      return false;
   }
   
   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Deinitialize module                                              |
//+------------------------------------------------------------------+
void CIML_VWAP_Module::Deinitialize()
{
   if(m_atr_handle != INVALID_HANDLE)
   {
      IndicatorRelease(m_atr_handle);
      m_atr_handle = INVALID_HANDLE;
   }
   m_config = NULL;
   m_session_engine = NULL;
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Get the starting time for the anchored VWAP calculation          |
//+------------------------------------------------------------------+
datetime CIML_VWAP_Module::GetAnchorTime(datetime current_time)
{
   MqlDateTime dt;
   TimeToStruct(current_time, dt);
   
   if(m_anchor == VWAP_ANCHOR_DAILY)
   {
      dt.hour = 0;
      dt.min = 0;
      dt.sec = 0;
   }
   else if(m_anchor == VWAP_ANCHOR_LONDON && m_session_engine != NULL)
   {
      dt.hour = m_session_engine->GetLondonStartHour();
      dt.min = 0;
      dt.sec = 0;
      datetime anchor_time = StructToTime(dt);
      if(anchor_time > current_time) {
         anchor_time -= 24 * 3600;
      }
      return anchor_time;
   }
   else if(m_anchor == VWAP_ANCHOR_NEWYORK && m_session_engine != NULL)
   {
      dt.hour = m_session_engine->GetNYStartHour();
      dt.min = 0;
      dt.sec = 0;
      datetime anchor_time = StructToTime(dt);
      if(anchor_time > current_time) {
         anchor_time -= 24 * 3600;
      }
      return anchor_time;
   }
   else
   {
      dt.hour = 0;
      dt.min = 0;
      dt.sec = 0;
   }
   
   return StructToTime(dt);
}

//+------------------------------------------------------------------+
//| Fetch latest ATR value for distance normalization                |
//+------------------------------------------------------------------+
double CIML_VWAP_Module::GetATR()
{
   if(m_atr_handle == INVALID_HANDLE) return 0.0;
   double atr[1];
   if(CopyBuffer(m_atr_handle, 0, 0, 1, atr) > 0)
      return atr[0];
   return 0.0;
}

//+------------------------------------------------------------------+
//| Calculate and update VWAP metrics                                |
//+------------------------------------------------------------------+
bool CIML_VWAP_Module::Update()
{
   if(m_status != IML_STATUS_READY) return false;
   
   datetime now = TimeCurrent();
   datetime anchor_time = GetAnchorTime(now);
   
   // Get bars since anchor
   MqlRates rates[];
   int copied = CopyRates(m_symbol, m_timeframe, anchor_time, now, rates);
   if(copied <= 0) return false;
   
   double sum_pv = 0.0;
   double sum_v = 0.0;
   double sum_pv_squared = 0.0;
   
   for(int i = 0; i < copied; i++)
   {
      double typical_price = (rates[i].high + rates[i].low + rates[i].close) / 3.0;
      double vol = (double)rates[i].tick_volume; // using tick volume as requested
      if(rates[i].real_volume > 0) vol = (double)rates[i].real_volume;
      
      sum_pv += typical_price * vol;
      sum_v += vol;
   }
   
   if(sum_v == 0.0) return false;
   
   m_prev_vwap_value = m_vwap_value;
   m_vwap_value = sum_pv / sum_v;
   
   // Calculate standard deviation for bands
   for(int i = 0; i < copied; i++)
   {
      double typical_price = (rates[i].high + rates[i].low + rates[i].close) / 3.0;
      double vol = (double)rates[i].tick_volume;
      if(rates[i].real_volume > 0) vol = (double)rates[i].real_volume;
      
      double diff = typical_price - m_vwap_value;
      sum_pv_squared += vol * diff * diff;
   }
   
   double variance = sum_pv_squared / sum_v;
   double std_dev = MathSqrt(variance);
   
   m_std_dev_1 = std_dev;
   m_std_dev_2 = std_dev * 2.0;
   m_std_dev_3 = std_dev * 3.0;
   
   // Build snapshot
   m_snapshot.time = now;
   m_snapshot.vwap = m_vwap_value;
   m_snapshot.std_dev_upper_1 = m_vwap_value + m_std_dev_1;
   m_snapshot.std_dev_lower_1 = m_vwap_value - m_std_dev_1;
   m_snapshot.std_dev_upper_2 = m_vwap_value + m_std_dev_2;
   m_snapshot.std_dev_lower_2 = m_vwap_value - m_std_dev_2;
   m_snapshot.std_dev_upper_3 = m_vwap_value + m_std_dev_3;
   m_snapshot.std_dev_lower_3 = m_vwap_value - m_std_dev_3;
   
   double current_close = rates[copied - 1].close;
   double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   if(point == 0.0) point = 0.00001;
   
   m_snapshot.distance_points = (current_close - m_vwap_value) / point;
   
   double atr = GetATR();
   if(atr > 0.0)
      m_snapshot.distance_atr = (current_close - m_vwap_value) / atr;
   else
      m_snapshot.distance_atr = 0.0;
      
   m_snapshot.slope = (m_vwap_value - m_prev_vwap_value) / point;
   m_snapshot.is_above_vwap = (current_close > m_vwap_value);
   
   // Reclaim & Rejection events
   m_snapshot.is_reclaim = false;
   m_snapshot.is_rejection = false;
   
   if(copied >= 2)
   {
      double prev_close = rates[copied - 2].close;
      double current_high = rates[copied - 1].high;
      double current_low = rates[copied - 1].low;
      double current_open = rates[copied - 1].open;
      
      // Reclaim logic: Crossed over VWAP compared to previous close
      if(prev_close < m_prev_vwap_value && current_close > m_vwap_value)
         m_snapshot.is_reclaim = true;
      if(prev_close > m_prev_vwap_value && current_close < m_vwap_value)
         m_snapshot.is_reclaim = true;
         
      // Rejection logic: Pierced VWAP but closed back in original direction
      if(current_high > m_vwap_value && current_close < m_vwap_value && current_open < m_vwap_value)
         m_snapshot.is_rejection = true;
      if(current_low < m_vwap_value && current_close > m_vwap_value && current_open > m_vwap_value)
         m_snapshot.is_rejection = true;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Get the latest populated snapshot                                |
//+------------------------------------------------------------------+
bool CIML_VWAP_Module::GetSnapshot(VWAPSnapshot &snapshot)
{
   if(m_status != IML_STATUS_READY) return false;
   snapshot = m_snapshot;
   return true;
}

#endif // IML_VWAP_MODULE_MQH
