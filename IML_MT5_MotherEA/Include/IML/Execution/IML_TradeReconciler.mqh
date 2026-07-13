//+------------------------------------------------------------------+
//|                                        IML_TradeReconciler.mqh   |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_TRADERECONCILER_MQH
#define IML_TRADERECONCILER_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"
#include "IML_PositionManager.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_TradeReconciler                                       |
//| Reconciles MT5 positions with local state.                       |
//+------------------------------------------------------------------+
class CIML_TradeReconciler
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   long m_magic_number;
   bool m_is_dirty;

public:
   CIML_TradeReconciler();
  ~CIML_TradeReconciler();

   bool Initialize(long magic_number);
   void Deinitialize();

   void Reconcile(CIML_PositionManager* pos_mgr);
   
   bool IsDirty() const { return m_is_dirty; }
   bool ResolveOrphans(bool close_orphans);

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

CIML_TradeReconciler::CIML_TradeReconciler()
{
   m_status = IML_STATUS_UNINITIALIZED;
   m_magic_number = 0;
   m_is_dirty = false;
}

CIML_TradeReconciler::~CIML_TradeReconciler()
{
   Deinitialize();
}

bool CIML_TradeReconciler::Initialize(long magic_number)
{
   m_magic_number = magic_number;
   m_status = IML_STATUS_READY;
   return true;
}

void CIML_TradeReconciler::Deinitialize()
{
   m_status = IML_STATUS_UNINITIALIZED;
}

void CIML_TradeReconciler::Reconcile(CIML_PositionManager* pos_mgr)
{
   if(m_status != IML_STATUS_READY || pos_mgr == NULL) return;
   
   m_is_dirty = false;
   int total_mt5 = PositionsTotal();
   
   // 1. Check for orphans (in MT5 but not in pos_mgr)
   for(int i = 0; i < total_mt5; i++)
   {
      ulong ticket = PositionGetTicket(i);
      long magic = PositionGetInteger(POSITION_MAGIC);
      
      if(magic != m_magic_number) continue;
      
      bool found = false;
      int tracked_count = pos_mgr->GetTrackedCount();
      for(int j = 0; j < tracked_count; j++)
      {
         if(pos_mgr->GetTrackedPosition(j).ticket == ticket)
         {
            found = true;
            // Detect symbol mismatch
            if(PositionGetString(POSITION_SYMBOL) != pos_mgr->GetTrackedPosition(j).symbol)
            {
               PrintFormat("[Reconciler] Symbol mismatch for ticket %I64u", ticket);
               m_is_dirty = true;
            }
            break;
         }
      }
      
      if(!found)
      {
         PrintFormat("[Reconciler] Orphan position detected: Ticket %I64u", ticket);
         m_is_dirty = true;
      }
   }
   
   // 2. Check for stale records (in pos_mgr but not in MT5)
   int tracked_count = pos_mgr->GetTrackedCount();
   for(int i = 0; i < tracked_count; i++)
   {
      ulong ticket = pos_mgr->GetTrackedPosition(i).ticket;
      if(!PositionSelectByTicket(ticket))
      {
         PrintFormat("[Reconciler] Stale local record detected: Ticket %I64u", ticket);
         m_is_dirty = true;
         // Pos mgr should clean this up, but we flag it
      }
   }
   
   if(m_is_dirty)
   {
      PrintFormat("[Reconciler] Reconciliation state is DIRTY. New entries blocked.");
   }
}

bool CIML_TradeReconciler::ResolveOrphans(bool close_orphans)
{
   if(!m_is_dirty) return true;
   
   if(close_orphans)
   {
      PrintFormat("[Reconciler] Attempting to close orphan positions.");
      int total_mt5 = PositionsTotal();
      for(int i = total_mt5 - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         long magic = PositionGetInteger(POSITION_MAGIC);
         if(magic == m_magic_number)
         {
            // Close logic
            MqlTradeRequest request;
            MqlTradeResult result;
            ZeroMemory(request);
            ZeroMemory(result);
            
            request.action = TRADE_ACTION_DEAL;
            request.position = ticket;
            request.symbol = PositionGetString(POSITION_SYMBOL);
            request.volume = PositionGetDouble(POSITION_VOLUME);
            request.magic = m_magic_number;
            request.deviation = 10;
            
            int type = (int)PositionGetInteger(POSITION_TYPE);
            if(type == POSITION_TYPE_BUY)
            {
               request.type = ORDER_TYPE_SELL;
               request.price = SymbolInfoDouble(request.symbol, SYMBOL_BID);
            }
            else
            {
               request.type = ORDER_TYPE_BUY;
               request.price = SymbolInfoDouble(request.symbol, SYMBOL_ASK);
            }
            
            // Simplified filling
            request.type_filling = ORDER_FILLING_IOC;
            
            OrderSend(request, result);
         }
      }
      m_is_dirty = false;
   }
   return !m_is_dirty;
}

#endif // IML_TRADERECONCILER_MQH
