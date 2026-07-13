//+------------------------------------------------------------------+
//|                                           IML_SpreadMonitor.mqh  |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_SPREAD_MONITOR_MQH
#define IML_SPREAD_MONITOR_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_SpreadMonitor                                         |
//| Threshold evaluation for trading execution security.            |
//+------------------------------------------------------------------+
class CIML_SpreadMonitor
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   string                 m_symbol;
   double                 m_max_spread_points;
   double                 m_historical_avg_spread;

public:
   CIML_SpreadMonitor();
  ~CIML_SpreadMonitor();

   bool     Initialize(string symbol, double max_spread_points = 50.0);
   void     Deinitialize();

   // Core verification gates
   bool     IsSpreadSafe();
   double   GetCurrentSpreadPoints();
   void     UpdateHistoricalAverage(double current_spread);

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_SpreadMonitor::CIML_SpreadMonitor() : m_status(IML_STATUS_UNINITIALIZED),
                                           m_symbol(""),
                                           m_max_spread_points(50.0),
                                           m_historical_avg_spread(0.0)
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_SpreadMonitor::~CIML_SpreadMonitor()
{
}

//+------------------------------------------------------------------+
//| Initialize Config Parameters                                     |
//+------------------------------------------------------------------+
bool CIML_SpreadMonitor::Initialize(string symbol, double max_spread_points = 50.0)
{
   m_status = IML_STATUS_INITIALIZING;
   m_symbol = symbol;
   m_max_spread_points = max_spread_points;
   m_historical_avg_spread = 0.0;

   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Terminate Spread Monitor Properties                              |
//+------------------------------------------------------------------+
void CIML_SpreadMonitor::Deinitialize()
{
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Checks current spread against configured maximum point threshold  |
//+------------------------------------------------------------------+
bool CIML_SpreadMonitor::IsSpreadSafe()
{
   double current_spread = GetCurrentSpreadPoints();
   if(current_spread < 0.0)
   {
      return false; // Error reading data
   }

   // Return true only if spread does not exceed critical constraints
   return (current_spread <= m_max_spread_points);
}

//+------------------------------------------------------------------+
//| Returns running spread in points                                 |
//+------------------------------------------------------------------+
double CIML_SpreadMonitor::GetCurrentSpreadPoints()
{
   double bid = SymbolInfoDouble(m_symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(m_symbol, SYMBOL_ASK);
   double point = SymbolInfoDouble(m_symbol, SYMBOL_POINT);

   if(point <= 0)
   {
      return -1.0;
   }

   return (ask - bid) / point;
}

//+------------------------------------------------------------------+
//| Simple recursive moving average updating                         |
//+------------------------------------------------------------------+
void CIML_SpreadMonitor::UpdateHistoricalAverage(double current_spread)
{
   if(m_historical_avg_spread == 0.0)
   {
      m_historical_avg_spread = current_spread;
   }
   else
   {
      // 10-period smoothing equivalent
      m_historical_avg_spread = (m_historical_avg_spread * 0.9) + (current_spread * 0.1);
   }
}

#endif // IML_SPREAD_MONITOR_MQH
