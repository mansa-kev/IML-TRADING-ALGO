//+------------------------------------------------------------------+
//|                                             IML_MarketData.mqh   |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_MARKET_DATA_MQH
#define IML_MARKET_DATA_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_MarketData                                            |
//| Aggregates real-time feeds, bid/ask histories, and indicators.   |
//+------------------------------------------------------------------+
class CIML_MarketData
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   string                 m_symbol;
   IML_MarketTick         m_recent_ticks[];
   int                    m_max_ticks_stored;

public:
   CIML_MarketData();
  ~CIML_MarketData();

   bool     Initialize(string symbol, int max_ticks = 100);
   void     Deinitialize();

   // Updating and tracking price points
   bool     UpdateTickData();
   
   // Accessors
   bool     GetLatestTick(IML_MarketTick &tick);
   double   GetAverageSpreadPoints(int num_ticks = 10);
   double   GetVolatilityATR(ENUM_TIMEFRAMES tf, int period);

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_MarketData::CIML_MarketData() : m_status(IML_STATUS_UNINITIALIZED),
                                     m_symbol(""),
                                     m_max_ticks_stored(100)
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_MarketData::~CIML_MarketData()
{
}

//+------------------------------------------------------------------+
//| Initialize memory caches                                         |
//+------------------------------------------------------------------+
bool CIML_MarketData::Initialize(string symbol, int max_ticks = 100)
{
   m_status = IML_STATUS_INITIALIZING;
   m_symbol = symbol;
   m_max_ticks_stored = max_ticks;

   ArrayResize(m_recent_ticks, 0);
   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Terminate memory structures                                      |
//+------------------------------------------------------------------+
void CIML_MarketData::Deinitialize()
{
   ArrayFree(m_recent_ticks);
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Queries current terminal tick and queues into history array      |
//+------------------------------------------------------------------+
bool CIML_MarketData::UpdateTickData()
{
   MqlTick last_tick;
   if(!SymbolInfoTick(m_symbol, last_tick))
   {
      return false;
   }

   IML_MarketTick new_tick;
   new_tick.time          = last_tick.time;
   new_tick.bid           = last_tick.bid;
   new_tick.ask           = last_tick.ask;
   new_tick.last          = last_tick.last;
   new_tick.volume        = last_tick.tick_volume;
   
   double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   new_tick.spread_points = (point > 0) ? (last_tick.ask - last_tick.bid) / point : 0.0;

   // Push to array queue (simulating a ring buffer)
   int current_size = ArraySize(m_recent_ticks);
   if(current_size < m_max_ticks_stored)
   {
      ArrayResize(m_recent_ticks, current_size + 1);
      current_size++;
   }

   // Shift elements
   for(int i = current_size - 1; i > 0; i--)
   {
      m_recent_ticks[i] = m_recent_ticks[i - 1];
   }
   m_recent_ticks[0] = new_tick;

   return true;
}

//+------------------------------------------------------------------+
//| Retrieve latest cached tick                                      |
//+------------------------------------------------------------------+
bool CIML_MarketData::GetLatestTick(IML_MarketTick &tick)
{
   if(ArraySize(m_recent_ticks) == 0)
   {
      return false;
   }
   tick = m_recent_ticks[0];
   return true;
}

//+------------------------------------------------------------------+
//| Calculates historical average spread to detect abnormal values    |
//+------------------------------------------------------------------+
double CIML_MarketData::GetAverageSpreadPoints(int num_ticks = 10)
{
   int size = ArraySize(m_recent_ticks);
   if(size == 0)
   {
      return 0.0;
   }

   int count = MathMin(size, num_ticks);
   double sum = 0.0;
   for(int i = 0; i < count; i++)
   {
      sum += m_recent_ticks[i].spread_points;
   }

   return sum / count;
}

//+------------------------------------------------------------------+
//| Retrieves ATR value using platform native indicator handles      |
//+------------------------------------------------------------------+
double CIML_MarketData::GetVolatilityATR(ENUM_TIMEFRAMES tf, int period)
{
   int handle = iATR(m_symbol, tf, period);
   if(handle == INVALID_HANDLE)
   {
      return 0.0;
   }

   double val[1];
   if(CopyBuffer(handle, 0, 0, 1, val) <= 0)
   {
      IndicatorRelease(handle);
      return 0.0;
   }

   IndicatorRelease(handle);
   return val[0];
}

#endif // IML_MARKET_DATA_MQH
