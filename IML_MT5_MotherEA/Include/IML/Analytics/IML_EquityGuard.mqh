//+------------------------------------------------------------------+
//|                                             IML_EquityGuard.mqh  |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_EQUITY_GUARD_MQH
#define IML_EQUITY_GUARD_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_EquityGuard                                           |
//| Dynamic equity protection and trailing account protection logic. |
//+------------------------------------------------------------------+
class CIML_EquityGuard
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   
   double                 m_starting_equity;
   double                 m_peak_equity;
   double                 m_drawdown_limit_pct;

public:
   CIML_EquityGuard();
  ~CIML_EquityGuard();

   bool     Initialize(double drawdown_limit_pct = 5.0);
   void     Deinitialize();

   // Core guard checks
   bool     IsEquitySafe();
   void     UpdateDrawdownState();
   
   // Getters
   double   GetRunningDrawdownPercent();
   double   GetPeakEquity() const { return m_peak_equity; }

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_EquityGuard::CIML_EquityGuard() : m_status(IML_STATUS_UNINITIALIZED),
                                       m_starting_equity(0.0),
                                       m_peak_equity(0.0),
                                       m_drawdown_limit_pct(5.0)
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_EquityGuard::~CIML_EquityGuard()
{
}

//+------------------------------------------------------------------+
//| Initialize Starting Account Balances                             |
//+------------------------------------------------------------------+
bool CIML_EquityGuard::Initialize(double drawdown_limit_pct = 5.0)
{
   m_status = IML_STATUS_INITIALIZING;
   
   m_starting_equity = AccountInfoDouble(ACCOUNT_EQUITY);
   m_peak_equity = m_starting_equity;
   m_drawdown_limit_pct = drawdown_limit_pct;

   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Terminate Guard properties                                       |
//+------------------------------------------------------------------+
void CIML_EquityGuard::Deinitialize()
{
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Dynamic evaluation of trailing account equity drawdown            |
//+------------------------------------------------------------------+
void CIML_EquityGuard::UpdateDrawdownState()
{
   if(m_status != IML_STATUS_READY)
      return;

   double current_equity = AccountInfoDouble(ACCOUNT_EQUITY);
   
   // Update absolute peak reference
   if(current_equity > m_peak_equity)
   {
      m_peak_equity = current_equity;
   }
}

//+------------------------------------------------------------------+
//| Real-time validation gate checking drawdown limit breaches       |
//+------------------------------------------------------------------+
bool CIML_EquityGuard::IsEquitySafe()
{
   if(m_status != IML_STATUS_READY)
      return false;

   UpdateDrawdownState();
   double current_dd = GetRunningDrawdownPercent();

   // Trigger block if drawdown is higher than specified risk limitations
   return (current_dd < m_drawdown_limit_pct);
}

//+------------------------------------------------------------------+
//| Computes drawdown percentage based on high peak limits            |
//+------------------------------------------------------------------+
double CIML_EquityGuard::GetRunningDrawdownPercent()
{
   double current_equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(m_peak_equity <= 0.0)
   {
      return 0.0;
   }

   return ((m_peak_equity - current_equity) / m_peak_equity) * 100.0;
}

#endif // IML_EQUITY_GUARD_MQH
