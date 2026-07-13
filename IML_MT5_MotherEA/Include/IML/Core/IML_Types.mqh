//+------------------------------------------------------------------+
//|                                                    IML_Types.mqh |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_TYPES_MQH
#define IML_TYPES_MQH

#include "IML_Constants.mqh"

//--- System & Module Statuses
enum ENUM_IML_MODULE_STATUS
{
   IML_STATUS_UNINITIALIZED = 0, // Not loaded
   IML_STATUS_INITIALIZING  = 1, // Loading phase
   IML_STATUS_READY         = 2, // Active and operational
   IML_STATUS_WARN          = 3, // Operational with non-fatal anomalies
   IML_STATUS_FAILED        = 4, // Fatal failure, requires halt
   IML_STATUS_DISABLED      = 5  // Deactivated by supervisor
};

//--- Operational Session States
enum ENUM_IML_SESSION_STATE
{
   IML_SESSION_CLOSED       = 0, // Outside trading window
   IML_SESSION_PRE_OPEN     = 1, // Warm-up / liquidity check window
   IML_SESSION_ACTIVE       = 2, // Open, fully executable
   IML_SESSION_POST_CLOSE   = 3  // Cooling down / no new entries
};

//--- Trade Direction Enums
enum ENUM_IML_TRADE_DIRECTION
{
   IML_DIRECTION_NEUTRAL    = 0,
   IML_DIRECTION_BUY        = 1,
   IML_DIRECTION_SELL       = -1
};

//+------------------------------------------------------------------+
//| Phase 2 Required Enums                                           |
//+------------------------------------------------------------------+

enum EngineType
{
   ENGINE_TYPE_PMOR,
   ENGINE_TYPE_TMV,
   ENGINE_TYPE_AMD,
   ENGINE_TYPE_SAE
};

enum StrategyType
{
   STRATEGY_PMOR_CONTINUATION,
   STRATEGY_PMOR_EXHAUSTION_REVERSAL,
   STRATEGY_TMV,
   STRATEGY_AMD,
   STRATEGY_SAE
};

enum EngineId
{
   ENGINE_PMOR,
   ENGINE_TMV,
   ENGINE_AMD,
   ENGINE_SAE
};

enum StrategyId
{
   PMOR_CONTINUATION_BREAKOUT,
   PMOR_EXHAUSTION_REVERSAL,
   TMV_TREND_CONTINUATION,
   AMD_ACCUMULATION_MANIPULATION_DISTRIBUTION,
   SAE_STATISTICAL_ANOMALY_EDGE
};

enum Direction
{
   DIR_NONE,
   DIR_LONG,
   DIR_SHORT
};

enum SignalStrength
{
   SIGNAL_NONE,
   SIGNAL_WEAK,
   SIGNAL_NORMAL,
   SIGNAL_STRONG,
   SIGNAL_PRIORITY
};

enum RegimeType
{
   REGIME_UNKNOWN,
   REGIME_TRENDING_UP,
   REGIME_TRENDING_DOWN,
   REGIME_MEAN_REVERTING,
   REGIME_VOLATILE,
   REGIME_COMPRESSION,
   REGIME_RANDOM
};

enum SessionType
{
   SESSION_NONE,
   SESSION_LONDON,
   SESSION_NEWYORK
};

enum SupervisorTier
{
   TIER_BLOCKED,
   TIER_WATCH_ONLY,
   TIER_MICRO,
   TIER_NORMAL,
   TIER_PRIORITY
};

enum RiskVerdict
{
   RISK_REJECTED,
   RISK_APPROVED
};

enum TradeLifecycleStatus
{
   TRADE_NONE,
   TRADE_PENDING,
   TRADE_OPEN,
   TRADE_CLOSED,
   TRADE_REJECTED
};

//+------------------------------------------------------------------+
//| Core Structs                                                     |
//+------------------------------------------------------------------+

struct CandleData
{
   datetime time;
   double   open;
   double   high;
   double   low;
   double   close;
   long     tick_volume;
   long     volume;
   int      spread;
};

struct MarketSnapshot
{
   datetime             time;
   string               symbol;
   double               bid;
   double               ask;
   double               spread_points;
   RegimeType           regime;
   SessionType          session;
   double               atr_14;
   double               current_volatility;
};

struct PMORRange
{
   datetime             london_start;
   datetime             london_end;
   double               london_high;
   double               london_low;
   bool                 london_valid;
   
   datetime             ny_start;
   datetime             ny_end;
   double               ny_high;
   double               ny_low;
   bool                 ny_valid;
};

struct VWAPSnapshot
{
   datetime time;
   double   vwap;
   double   std_dev_upper_1;
   double   std_dev_lower_1;
   double   std_dev_upper_2;
   double   std_dev_lower_2;
   double   std_dev_upper_3;
   double   std_dev_lower_3;
   double   distance_points;
   double   distance_atr;
   double   slope;
   bool     is_above_vwap;
   bool     is_reclaim;
   bool     is_rejection;
};

struct SignalCandidate
{
   string               symbol;
   EngineId             engineId;
   StrategyId           strategyId;
   Direction            direction;
   double               entryPrice;
   double               stopLoss;
   double               takeProfit1;
   double               takeProfit2;
   double               confidence;
   double               rawScore;
   datetime             timestamp;
   datetime             expiryTime;
   SessionType          sessionType;
   RegimeType           regimeType;
   double               vwapDistance;
   string               reason;
   string               traceId;
};

struct MiniGovernorVerdict
{
   bool                 passed;
   EngineId             engineId;
   StrategyId           strategyId;
   double               score;
   SupervisorTier       suggestedTier;
   string               rejectionReason;
   double               adjustedConfidence;
};

struct SupervisorDecision
{
   bool                 approved;
   SupervisorTier       finalTier;
   double               finalScore;
   double               riskMultiplier;
   string               rejectionReason;
   EngineId             dominantEngine;
   string               supportingEngines;
   string               conflictEngines;
   string               reason;
   string               traceId;
   datetime             decision_time;
};

struct RiskDecision
{
   RiskVerdict          verdict;
   double               calculatedLots;
   double               actualRiskMoney;
   double               actualRiskPercent;
   double               rewardToRisk;
   string               rejectionReason;
   double               marginRequired;
   string               traceId;
};

struct ExecutionIntent
{
   EngineId             engineId;
   StrategyId           strategyId;
   string               symbol;
   Direction            direction;
   double               volume;
   double               price_target;
   double               stop_loss;
   double               take_profit;
   string               comment;
   int                  max_slippage;
   string               traceId;
};

struct ManagedPosition
{
   ulong                ticket;
   long                 magic;
   string               symbol;
   EngineId             engineId;
   StrategyId           strategyId;
   Direction            direction;
   double               volume;
   double               entry_price;
   double               current_price;
   double               initial_stop_loss;
   double               initial_take_profit;
   double               stop_loss;
   double               take_profit;
   double               profit;
   datetime             time_open;
   TradeLifecycleStatus status;
   string               traceId;
};

struct PerformanceRecord
{
   datetime             start_time;
   datetime             end_time;
   double               initial_balance;
   double               final_balance;
   double               net_profit;
   double               max_drawdown_amount;
   double               max_drawdown_percent;
   int                  total_trades;
   int                  winning_trades;
   int                  losing_trades;
   double               profit_factor;
};

//--- Order Profiles for execution management
struct SymbolProfile
{
   string logical_symbol;  // e.g., GER40, US100
   string broker_symbol;   // e.g., DE40, NAS100
   int    digits;
   double point;
   double tick_size;
   double tick_value;
   double volume_min;
   double volume_max;
   double volume_step;
   double contract_size;
   int    stops_level;
   int    freeze_level;
   int    spread;
};

struct IML_OrderProfile
{
   ulong                      ticket;           // Execution ticket id
   long                       magic;            // Unique Strategy Magic identifier
   string                     symbol;           // Instrument identifier
   ENUM_IML_TRADE_DIRECTION   direction;        // Direction buy or sell
   double                     volume;           // Loaded lot size
   double                     price_entry;      // Actual fill price
   double                     price_sl;         // Dynamic stop loss
   double                     price_tp;         // Dynamic take profit
   datetime                   time_open;        // Logged entry timestamp
   string                     comment;          // Execution signature comment
};

//--- System State Snapshot
struct IML_RuntimeState
{
   datetime                   last_state_sync;  // Last cached state time
   double                     starting_equity;  // Beginning balance of session
   double                     peak_equity;      // Daily/Session high-watermark
   double                     current_drawdown; // Calculated running drawdown %
   uint                       total_trades_today;// Trades processed within day
   bool                       kill_switch_active;// Override emergency stop state
};

//--- Advanced Market Tick data structures
struct IML_MarketTick
{
   datetime                   time;             // Tick timestamp
   double                     bid;              // Symbol Bid price
   double                     ask;              // Symbol Ask price
   double                     last;             // Last deal price
   ulong                      volume;           // Real tick volume
   double                     spread_points;    // Tick spread calculated in points
};

#endif // IML_TYPES_MQH
