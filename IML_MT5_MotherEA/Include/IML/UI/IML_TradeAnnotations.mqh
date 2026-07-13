//+------------------------------------------------------------------+
//|                                       IML_TradeAnnotations.mqh   |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_TRADEANNOTATIONS_MQH
#define IML_TRADEANNOTATIONS_MQH

#include "IML_ChartObjects.mqh"
#include "../Core/IML_Types.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_TradeAnnotations                                      |
//| Visually imprints trading decisions on MT5 charts.               |
//+------------------------------------------------------------------+
class CIML_TradeAnnotations
{
private:
   string m_prefix;

public:
   CIML_TradeAnnotations() : m_prefix("IML_TA_") {}
   ~CIML_TradeAnnotations() { ClearAll(); }

   void ClearAll()
   {
      CIML_ChartObjects::DeleteObjectsByPrefix(m_prefix);
   }

   void DrawPMORRange(datetime start_time, datetime end_time, double high_price, double low_price)
   {
      string base = m_prefix + "PMOR_";
      double mid = (high_price + low_price) / 2.0;

      // 4. PMOR range box
      CIML_ChartObjects::DrawRectangle(base + "Box", start_time, high_price, end_time, low_price, clrDarkGray, false);
      // 1. PMOR high line
      CIML_ChartObjects::DrawHLine(base + "High", high_price, clrRed, STYLE_DASH);
      // 2. PMOR low line
      CIML_ChartObjects::DrawHLine(base + "Low", low_price, clrDodgerBlue, STYLE_DASH);
      // 3. PMOR midpoint line
      CIML_ChartObjects::DrawHLine(base + "Mid", mid, clrGray, STYLE_DOT);
   }

   void DrawTradeExecution(const SignalCandidate &candidate, const SupervisorDecision &sup_decision, const RiskDecision &risk_decision)
   {
      string id = candidate.traceId;
      datetime time = TimeCurrent();
      
      // 9. Entry arrow
      uchar arrow = candidate.direction == DIR_LONG ? 233 : 234;
      color clr = candidate.direction == DIR_LONG ? clrDodgerBlue : clrCrimson;
      CIML_ChartObjects::DrawArrow(m_prefix + "Entry_" + id, time, candidate.entryPrice, arrow, clr, 2);
      
      // 10. Stop-loss line
      CIML_ChartObjects::DrawHLine(m_prefix + "SL_" + id, candidate.stopLoss, clrRed, STYLE_SOLID, 1);
      
      // 11. Take-profit line
      if(candidate.takeProfit1 > 0)
      {
         CIML_ChartObjects::DrawHLine(m_prefix + "TP1_" + id, candidate.takeProfit1, clrGreen, STYLE_SOLID, 1);
      }
      if(candidate.takeProfit2 > 0)
      {
         CIML_ChartObjects::DrawHLine(m_prefix + "TP2_" + id, candidate.takeProfit2, clrLimeGreen, STYLE_SOLID, 1);
      }
      
      // Labels 12-16
      string details = StringFormat("[%s] E:%s S:%s T:%d R:%.2f",
                                    id,
                                    EnumToString(candidate.engineId),
                                    EnumToString(candidate.strategyId),
                                    sup_decision.finalTier,
                                    risk_decision.actualRiskMoney);
                                    
      CIML_ChartObjects::DrawText(m_prefix + "Lbl_" + id, time, candidate.entryPrice, details, clrYellow);
   }
   
   void DrawLegMarkers(string traceId, datetime origin_time, double origin_price, datetime mid_time, double mid_price, datetime exhaust_time, double exhaust_price)
   {
      // 5. Breakout leg origin marker
      CIML_ChartObjects::DrawArrow(m_prefix + "LegOrigin_" + traceId, origin_time, origin_price, 108, clrYellow);
      // 6. Breakout leg 50% marker
      CIML_ChartObjects::DrawArrow(m_prefix + "Leg50_" + traceId, mid_time, mid_price, 108, clrOrange);
      // 7. Exhaustion extreme marker
      CIML_ChartObjects::DrawArrow(m_prefix + "Exhaust_" + traceId, exhaust_time, exhaust_price, 108, clrRed);
   }

   void DrawVWAPLine(datetime time, double vwap)
   {
      // 8. VWAP line (We draw it as dots historically, since we can't easily draw an indicator line from EA without buffers)
      CIML_ChartObjects::DrawArrow(m_prefix + "VWAP_" + TimeToString(time), time, vwap, 159, clrPurple);
   }
};

#endif // IML_TRADEANNOTATIONS_MQH
