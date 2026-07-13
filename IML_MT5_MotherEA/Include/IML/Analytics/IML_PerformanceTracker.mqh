//+------------------------------------------------------------------+
//|                                       IML_PerformanceTracker.mqh |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_PERFORMANCETRACKER_MQH
#define IML_PERFORMANCETRACKER_MQH

#include "IML_HistoricalMetrics.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_PerformanceTracker                                    |
//| Tracks and aggregates trading performance.                       |
//+------------------------------------------------------------------+
class CIML_PerformanceTracker
{
private:
   TradeRecord          m_records[];
   
   PerformanceMetrics   m_global_metrics;
   
   PerformanceMetrics   m_pmor_cont_metrics;
   PerformanceMetrics   m_pmor_exh_metrics;
   PerformanceMetrics   m_tmv_metrics;
   PerformanceMetrics   m_amd_metrics;
   PerformanceMetrics   m_sae_metrics;
   
   PerformanceMetrics   m_ger40_metrics;
   PerformanceMetrics   m_us100_metrics;
   
   PerformanceMetrics   m_long_metrics;
   PerformanceMetrics   m_short_metrics;
   
   PerformanceMetrics   m_asia_metrics;
   PerformanceMetrics   m_london_metrics;
   PerformanceMetrics   m_nyam_metrics;
   PerformanceMetrics   m_nypm_metrics;
   
   PerformanceMetrics   m_vwap_aligned_metrics;
   PerformanceMetrics   m_vwap_non_aligned_metrics;
   
   // We can also track rejected counts, but PerformanceMetrics is mainly for executed.
   int                  m_supervisor_rejections;

   void InitializeMetrics();

public:
   CIML_PerformanceTracker();
  ~CIML_PerformanceTracker();

   void AddRecord(const TradeRecord &record);
   
   bool ExportToCSV(string filename_prefix = "Mother_Report");
   
   // Accessors
   PerformanceMetrics GetGlobalMetrics() const { return m_global_metrics; }
};

CIML_PerformanceTracker::CIML_PerformanceTracker()
{
   ArrayResize(m_records, 0);
   InitializeMetrics();
}

CIML_PerformanceTracker::~CIML_PerformanceTracker()
{
}

void CIML_PerformanceTracker::InitializeMetrics()
{
   ResetMetrics(m_global_metrics);
   ResetMetrics(m_pmor_cont_metrics);
   ResetMetrics(m_pmor_exh_metrics);
   ResetMetrics(m_tmv_metrics);
   ResetMetrics(m_amd_metrics);
   ResetMetrics(m_sae_metrics);
   ResetMetrics(m_ger40_metrics);
   ResetMetrics(m_us100_metrics);
   ResetMetrics(m_long_metrics);
   ResetMetrics(m_short_metrics);
   ResetMetrics(m_asia_metrics);
   ResetMetrics(m_london_metrics);
   ResetMetrics(m_nyam_metrics);
   ResetMetrics(m_nypm_metrics);
   ResetMetrics(m_vwap_aligned_metrics);
   ResetMetrics(m_vwap_non_aligned_metrics);
   m_supervisor_rejections = 0;
}

void CIML_PerformanceTracker::AddRecord(const TradeRecord &record)
{
   int size = ArraySize(m_records);
   ArrayResize(m_records, size + 1);
   m_records[size] = record;
   
   if(record.rejection_reason != "")
   {
      m_supervisor_rejections++;
      return; // Do not calculate PnL metrics for rejected trades
   }
   
   UpdateMetrics(m_global_metrics, record);
   
   // Strategy
   if(record.strategy == STRATEGY_PMOR_CONTINUATION) UpdateMetrics(m_pmor_cont_metrics, record);
   else if(record.strategy == STRATEGY_PMOR_EXHAUSTION_REVERSAL) UpdateMetrics(m_pmor_exh_metrics, record);
   else if(record.strategy == STRATEGY_TMV) UpdateMetrics(m_tmv_metrics, record);
   else if(record.strategy == STRATEGY_AMD) UpdateMetrics(m_amd_metrics, record);
   else if(record.strategy == STRATEGY_SAE) UpdateMetrics(m_sae_metrics, record);
   
   // Symbol
   if(StringFind(record.symbol, "GER40") >= 0 || StringFind(record.symbol, "DAX") >= 0) UpdateMetrics(m_ger40_metrics, record);
   else if(StringFind(record.symbol, "US100") >= 0 || StringFind(record.symbol, "NDX") >= 0) UpdateMetrics(m_us100_metrics, record);
   
   // Direction
   if(record.direction == DIR_LONG) UpdateMetrics(m_long_metrics, record);
   else if(record.direction == DIR_SHORT) UpdateMetrics(m_short_metrics, record);
   
   // Session
   if(record.session == SESSION_ASIAN) UpdateMetrics(m_asia_metrics, record);
   else if(record.session == SESSION_LONDON) UpdateMetrics(m_london_metrics, record);
   else if(record.session == SESSION_NY_AM) UpdateMetrics(m_nyam_metrics, record);
   else if(record.session == SESSION_NY_PM) UpdateMetrics(m_nypm_metrics, record);
   
   // VWAP
   if(record.vwap_aligned) UpdateMetrics(m_vwap_aligned_metrics, record);
   else UpdateMetrics(m_vwap_non_aligned_metrics, record);
}

bool CIML_PerformanceTracker::ExportToCSV(string filename_prefix)
{
   string filename = "IML\\reports\\" + filename_prefix + "_" + TimeToString(TimeCurrent(), TIME_DATE|TIME_MINUTES) + ".csv";
   StringReplace(filename, ":", "");
   StringReplace(filename, " ", "_");
   StringReplace(filename, ".", "");
   
   int handle = FileOpen(filename, FILE_WRITE|FILE_CSV|FILE_ANSI, ',');
   if(handle == INVALID_HANDLE)
   {
      PrintFormat("[PerformanceTracker] Failed to create CSV report: %s (Error %d)", filename, GetLastError());
      return false;
   }
   
   // Header
   FileWrite(handle, "Timestamp", "Symbol", "Engine", "Strategy", "Direction", 
             "EntryPrice", "StopLoss", "TakeProfit", "ExitPrice", 
             "Result_R", "NetMoney", "Session", "SupervisorTier", 
             "RejectionReason", "TraceID", "VWAPAligned", "HoldTimeSec");
             
   int size = ArraySize(m_records);
   for(int i = 0; i < size; i++)
   {
      FileWrite(handle, 
                TimeToString(m_records[i].timestamp),
                m_records[i].symbol,
                EnumToString(m_records[i].engine),
                EnumToString(m_records[i].strategy),
                EnumToString(m_records[i].direction),
                DoubleToString(m_records[i].entry_price, 5),
                DoubleToString(m_records[i].stop_loss, 5),
                DoubleToString(m_records[i].take_profit, 5),
                DoubleToString(m_records[i].exit_price, 5),
                DoubleToString(m_records[i].result_r, 2),
                DoubleToString(m_records[i].net_money_result, 2),
                EnumToString(m_records[i].session),
                IntegerToString(m_records[i].supervisor_tier),
                m_records[i].rejection_reason,
                m_records[i].trace_id,
                m_records[i].vwap_aligned ? "YES" : "NO",
                IntegerToString(m_records[i].hold_time_seconds)
               );
   }
   
   FileClose(handle);
   PrintFormat("[PerformanceTracker] Report saved to %s", filename);
   return true;
}

#endif // IML_PERFORMANCETRACKER_MQH
