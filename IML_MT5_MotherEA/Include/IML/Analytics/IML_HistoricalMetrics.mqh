//+------------------------------------------------------------------+
//|                                        IML_HistoricalMetrics.mqh |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_HISTORICALMETRICS_MQH
#define IML_HISTORICALMETRICS_MQH

#include "../Core/IML_Types.mqh"

//+------------------------------------------------------------------+
//| Struct for Trade Record                                          |
//+------------------------------------------------------------------+
struct TradeRecord
{
   datetime          timestamp;
   string            symbol;
   EngineType        engine;
   StrategyType      strategy;
   Direction         direction;
   double            entry_price;
   double            stop_loss;
   double            take_profit;
   double            exit_price;
   double            result_r;
   double            net_money_result;
   SessionType       session;
   int               supervisor_tier;
   string            rejection_reason;
   string            trace_id;
   bool              vwap_aligned;
   int               hold_time_seconds;
};

//+------------------------------------------------------------------+
//| Struct for aggregated performance metrics                        |
//+------------------------------------------------------------------+
struct PerformanceMetrics
{
   int               total_trades;
   int               wins;
   int               losses;
   double            win_rate;
   double            average_r;
   double            profit_factor;
   double            max_drawdown;
   double            average_hold_time;
   
   // Raw accumulators
   double            total_profit_r;
   double            total_loss_r;
   int               total_hold_time;
   double            peak_equity_r;
   double            current_equity_r;
   double            current_drawdown_r;
};

//+------------------------------------------------------------------+
//| Initialization function for metrics                              |
//+------------------------------------------------------------------+
void ResetMetrics(PerformanceMetrics &metrics)
{
   ZeroMemory(metrics);
}

//+------------------------------------------------------------------+
//| Update metrics with a new trade record                           |
//+------------------------------------------------------------------+
void UpdateMetrics(PerformanceMetrics &metrics, const TradeRecord &record)
{
   // Only count executed trades (not rejected)
   if(record.rejection_reason != "") return;
   
   metrics.total_trades++;
   metrics.total_hold_time += record.hold_time_seconds;
   
   if(record.result_r > 0)
   {
      metrics.wins++;
      metrics.total_profit_r += record.result_r;
   }
   else if(record.result_r < 0)
   {
      metrics.losses++;
      metrics.total_loss_r += MathAbs(record.result_r);
   }
   
   metrics.current_equity_r += record.result_r;
   
   if(metrics.current_equity_r > metrics.peak_equity_r)
   {
      metrics.peak_equity_r = metrics.current_equity_r;
   }
   
   double current_dd = metrics.peak_equity_r - metrics.current_equity_r;
   if(current_dd > metrics.max_drawdown)
   {
      metrics.max_drawdown = current_dd;
   }
   
   if(metrics.total_trades > 0)
   {
      metrics.win_rate = (double)metrics.wins / metrics.total_trades * 100.0;
      metrics.average_r = metrics.current_equity_r / metrics.total_trades;
      metrics.average_hold_time = (double)metrics.total_hold_time / metrics.total_trades;
   }
   
   if(metrics.total_loss_r > 0)
   {
      metrics.profit_factor = metrics.total_profit_r / metrics.total_loss_r;
   }
   else
   {
      metrics.profit_factor = metrics.total_profit_r > 0 ? 999.0 : 0.0;
   }
}

#endif // IML_HISTORICALMETRICS_MQH
