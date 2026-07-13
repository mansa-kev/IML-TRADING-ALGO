//+------------------------------------------------------------------+
//|                                         IML_DashboardPanel.mqh   |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_DASHBOARDPANEL_MQH
#define IML_DASHBOARDPANEL_MQH

#include "IML_ChartObjects.mqh"
#include "../Core/IML_Types.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_DashboardPanel                                        |
//| On-chart display for system state and status.                    |
//+------------------------------------------------------------------+
class CIML_DashboardPanel
{
private:
   string m_prefix;
   int m_x;
   int m_y;
   int m_line_height;
   
   void DrawLine(int index, string text, color clr, int font_size = 10)
   {
      string name = m_prefix + "Line" + IntegerToString(index);
      CIML_ChartObjects::DrawLabel(name, m_x, m_y + (index * m_line_height), text, clr, font_size, "Consolas");
   }

public:
   CIML_DashboardPanel() : m_prefix("IML_DASH_"), m_x(20), m_y(30), m_line_height(16) {}
   ~CIML_DashboardPanel() { ClearAll(); }

   void ClearAll()
   {
      CIML_ChartObjects::DeleteObjectsByPrefix(m_prefix);
   }

   void UpdateDashboard(string symbol, 
                        SessionType session, 
                        bool trading_enabled,
                        int open_positions,
                        double daily_risk_used,
                        string pmor_state,
                        string vwap_state,
                        string active_signals,
                        string sup_decision,
                        string risk_verdict)
   {
      color clr = clrLightGray;
      color val_clr = clrWhite;
      
      DrawLine(0, "== MOTHER SUPERVISOR ==", clrDeepSkyBlue, 12);
      
      DrawLine(1, StringFormat("Symbol:          %s", symbol), clr);
      DrawLine(2, StringFormat("Session:         %s", EnumToString(session)), clr);
      
      color enable_clr = trading_enabled ? clrLimeGreen : clrCrimson;
      DrawLine(3, StringFormat("Trading Enabled: %s", trading_enabled ? "ON" : "OFF"), enable_clr);
      
      DrawLine(4, StringFormat("Open Positions:  %d", open_positions), clr);
      DrawLine(5, StringFormat("Daily Risk Used: %.2f%%", daily_risk_used), clr);
      
      DrawLine(6, "-------------------------", clrGray);
      
      DrawLine(7, StringFormat("PMOR State:      %s", pmor_state), val_clr);
      DrawLine(8, StringFormat("VWAP State:      %s", vwap_state), val_clr);
      DrawLine(9, StringFormat("Active Signals:  %s", active_signals), val_clr);
      
      DrawLine(10, "-------------------------", clrGray);
      
      DrawLine(11, StringFormat("Supervisor:      %s", sup_decision), clrGold);
      DrawLine(12, StringFormat("Risk Warden:     %s", risk_verdict), clrGold);
   }
};

#endif // IML_DASHBOARDPANEL_MQH
