//+------------------------------------------------------------------+
//|                                         IML_ExecutionManager.mqh |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_EXECUTIONMANAGER_MQH
#define IML_EXECUTIONMANAGER_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"
#include "IML_OrderBuilder.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_ExecutionManager                                      |
//| Single point of contact for interacting with the broker.         |
//+------------------------------------------------------------------+
class CIML_ExecutionManager
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   
   CIML_OrderBuilder m_order_builder;
   long              m_magic_number;
   bool              m_trading_enabled;
   
   string            m_processed_traces[];
   int               m_max_traces_history;
   
   bool              IsDuplicateTrace(string traceId);
   void              AddProcessedTrace(string traceId);

public:
   CIML_ExecutionManager();
  ~CIML_ExecutionManager();

   bool Initialize(long magic_number);
   void Deinitialize();

   void SetTradingEnabled(bool enabled) { m_trading_enabled = enabled; }

   bool ExecuteCandidate(const SignalCandidate &candidate, 
                         const SupervisorDecision &sup_decision, 
                         const RiskDecision &risk_decision);
                         
   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_ExecutionManager::CIML_ExecutionManager()
{
   m_status = IML_STATUS_UNINITIALIZED;
   m_magic_number = 0;
   m_trading_enabled = true;
   m_max_traces_history = 1000;
   ArrayResize(m_processed_traces, 0);
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_ExecutionManager::~CIML_ExecutionManager()
{
   Deinitialize();
}

//+------------------------------------------------------------------+
//| Initialize                                                       |
//+------------------------------------------------------------------+
bool CIML_ExecutionManager::Initialize(long magic_number)
{
   m_magic_number = magic_number;
   ArrayResize(m_processed_traces, 0);
   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Deinitialize                                                     |
//+------------------------------------------------------------------+
void CIML_ExecutionManager::Deinitialize()
{
   m_status = IML_STATUS_UNINITIALIZED;
   ArrayResize(m_processed_traces, 0);
}

//+------------------------------------------------------------------+
//| Check duplicate trace                                            |
//+------------------------------------------------------------------+
bool CIML_ExecutionManager::IsDuplicateTrace(string traceId)
{
   int size = ArraySize(m_processed_traces);
   for(int i = 0; i < size; i++)
   {
      if(m_processed_traces[i] == traceId) return true;
   }
   return false;
}

//+------------------------------------------------------------------+
//| Add processed trace                                              |
//+------------------------------------------------------------------+
void CIML_ExecutionManager::AddProcessedTrace(string traceId)
{
   int size = ArraySize(m_processed_traces);
   if(size >= m_max_traces_history)
   {
      // Shift array
      for(int i = 0; i < size - 1; i++)
      {
         m_processed_traces[i] = m_processed_traces[i + 1];
      }
      m_processed_traces[size - 1] = traceId;
   }
   else
   {
      ArrayResize(m_processed_traces, size + 1);
      m_processed_traces[size] = traceId;
   }
}

//+------------------------------------------------------------------+
//| ExecuteCandidate                                                 |
//+------------------------------------------------------------------+
bool CIML_ExecutionManager::ExecuteCandidate(const SignalCandidate &candidate, 
                                             const SupervisorDecision &sup_decision, 
                                             const RiskDecision &risk_decision)
{
   if(m_status != IML_STATUS_READY)
   {
      PrintFormat("[Execution] Refused: Manager not ready. Trace: %s", candidate.traceId);
      return false;
   }
   
   if(!m_trading_enabled || !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
   {
      PrintFormat("[Execution] Refused: Trading is disabled. Trace: %s", candidate.traceId);
      return false;
   }
   
   if(!sup_decision.approved)
   {
      PrintFormat("[Execution] Refused: Supervisor rejected candidate. Trace: %s", candidate.traceId);
      return false;
   }
   
   if(risk_decision.verdict != RISK_APPROVED)
   {
      PrintFormat("[Execution] Refused: Risk Warden rejected candidate. Trace: %s", candidate.traceId);
      return false;
   }
   
   if(candidate.symbol == "")
   {
      PrintFormat("[Execution] Refused: Invalid symbol. Trace: %s", candidate.traceId);
      return false;
   }
   
   if(risk_decision.calculatedLots <= 0)
   {
      PrintFormat("[Execution] Refused: Invalid volume. Trace: %s", candidate.traceId);
      return false;
   }
   
   if(candidate.stopLoss <= 0)
   {
      PrintFormat("[Execution] Refused: Invalid stop loss. Trace: %s", candidate.traceId);
      return false;
   }
   
   if(candidate.takeProfit1 <= 0 && candidate.takeProfit2 <= 0)
   {
      PrintFormat("[Execution] Refused: Invalid take profit. Trace: %s", candidate.traceId);
      return false;
   }
   
   if(IsDuplicateTrace(candidate.traceId))
   {
      PrintFormat("[Execution] Refused: Duplicate Trace ID detected. Trace: %s", candidate.traceId);
      return false;
   }
   
   // 3. Build order request.
   MqlTradeRequest request;
   if(!m_order_builder.BuildRequest(candidate, risk_decision, m_magic_number, request))
   {
      PrintFormat("[Execution] Refused: Failed to build order request. Trace: %s", candidate.traceId);
      return false;
   }
   
   // 8. Validate final request before sending.
   MqlTradeCheckResult check_result;
   if(!m_order_builder.ValidateRequest(request, check_result))
   {
      PrintFormat("[Execution] Refused: Order validation failed. Retcode: %d, Msg: %s. Trace: %s", 
                  check_result.retcode, check_result.comment, candidate.traceId);
      return false;
   }
   
   // 4. Submit market order
   MqlTradeResult result;
   ZeroMemory(result);
   
   PrintFormat("[Execution] Sending Order: Symbol=%s, Type=%d, Vol=%.2f, Price=%.5f, SL=%.5f, TP=%.5f. Trace: %s",
               request.symbol, request.type, request.volume, request.price, request.sl, request.tp, candidate.traceId);
               
   if(OrderSend(request, result))
   {
      // 5. Record broker response
      PrintFormat("[Execution] Order Success: Deal=%I64u, Order=%I64u, Vol=%.2f, Price=%.5f. Retcode=%d. Trace: %s",
                  result.deal, result.order, result.volume, result.price, result.retcode, candidate.traceId);
      
      // 7. Prevent duplicate submissions.
      AddProcessedTrace(candidate.traceId);
      
      // 8. Update StateStore with pending or open position. (Future implementation or external call)
      // 9. Send trade annotation to chart module. (Future implementation or external call)
      
      return true;
   }
   else
   {
      // 6. Handle failure codes. Do not hide broker errors. Expose exact return code and message.
      PrintFormat("[Execution] Order Failed: Retcode=%d. Trace: %s", result.retcode, candidate.traceId);
      return false;
   }
}

#endif // IML_EXECUTIONMANAGER_MQH
