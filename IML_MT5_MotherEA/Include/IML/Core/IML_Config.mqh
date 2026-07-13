//+------------------------------------------------------------------+
//|                                                   IML_Config.mqh |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_CONFIG_MQH
#define IML_CONFIG_MQH

#include "IML_Constants.mqh"
#include "IML_Types.mqh"

//+------------------------------------------------------------------+
//| INPUT PARAMETERS (MetaTrader Input Panel)                        |
//+------------------------------------------------------------------+
input group "=== GLOBAL SYSTEM SETTINGS ==="
input long     Inp_MagicNumber                   = IML_DEFAULT_MAGIC;                  // Global EA Magic Number
input bool     Inp_TradingEnabled                = true;                               // Trading Enabled
input bool     Inp_AllowLong                     = true;                               // Allow Long Trades
input bool     Inp_AllowShort                    = true;                               // Allow Short Trades
input string   Inp_AllowedSymbols                = "EURUSD,GBPUSD,GER40,US100,GOLD";    // Allowed Symbols (comma-separated)

input group "=== RISK LIMITATIONS ==="
input double   Inp_MaxRiskPerTradePercent        = 1.5;                                // Max Risk Per Trade (%)
input double   Inp_MaxDailyLossPercent           = 5.0;                                // Max Daily Loss Limit (%)
input int      Inp_MaxTradesPerDay               = 20;                                 // Max Trades Per Day
input int      Inp_MaxTradesPerSymbolPerDay      = 5;                                  // Max Trades Per Symbol Per Day
input int      Inp_MaxOpenPositions              = 10;                                 // Max Concurrently Open Positions

input group "=== SPREAD PROTECTION ==="
input int      Inp_MaxSpreadPointsGER40          = 30;                                 // Max Spread Points for GER40
input int      Inp_MaxSpreadPointsUS100          = 40;                                 // Max Spread Points for US100

input group "=== ENGINE SELECTION ==="
input bool     Inp_UsePMOR                       = true;                               // Use PMOR (Pattern Momentum Range) Engine
input bool     Inp_UseTMV                        = true;                               // Use TMV (Trend Momentum Volatility) Engine
input bool     Inp_UseAMD                        = true;                               // Use AMD (Accumulation Manipulation Distribution) Engine
input bool     Inp_UseSAE                        = true;                               // Use SAE (Statistical Anomaly Edge) Engine
input bool     Inp_UseVWAPFilter                 = true;                               // Use VWAP Filter

input group "=== PMOR SESSION TIME WINDOWS ==="
input string   Inp_LondonPMORStart               = "08:00";                            // London PMOR Session Start (HH:MM)
input string   Inp_LondonPMOREnd                 = "10:00";                            // London PMOR Session End (HH:MM)
input string   Inp_NewYorkPMORStart              = "13:30";                            // New York PMOR Session Start (HH:MM)
input string   Inp_NewYorkPMOREnd                = "15:30";                            // New York PMOR Session End (HH:MM)
input int      Inp_BreakoutExecutionWindow       = 15;                                 // Breakout Execution Window (Minutes)
input int      Inp_ExhaustionExecutionWindow     = 30;                                 // Exhaustion Execution Window (Minutes)

input group "=== COLD SYSTEM CONTROLS ==="
input bool     Inp_StateRecovery                 = true;                               // Enable state cache recovery on startup
input bool     Inp_ForceFileLogging              = true;                               // Always log diagnostic statements to files

//+------------------------------------------------------------------+
//| CLASS CIML_Config                                                |
//| Multi-factor inputs validator and settings manager.              |
//+------------------------------------------------------------------+
class CIML_Config
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   
   // Global EA parameters
   long     m_magic_number;
   bool     m_trading_enabled;
   bool     m_allow_long;
   bool     m_allow_short;
   string   m_allowed_symbols;

   // Risk controls
   double   m_max_risk_per_trade_pct;
   double   m_max_daily_loss_pct;
   int      m_max_trades_per_day;
   int      m_max_trades_per_symbol_per_day;
   int      m_max_open_positions;

   // Spread bounds
   int      m_max_spread_points_ger40;
   int      m_max_spread_points_us100;

   // Engine toggles & filters
   bool     m_use_pmor;
   bool     m_use_tmv;
   bool     m_use_amd;
   bool     m_use_sae;
   bool     m_use_vwap_filter;

   // Time windows
   string   m_london_pmor_start;
   string   m_london_pmor_end;
   string   m_newyork_pmor_start;
   string   m_newyork_pmor_end;
   int      m_breakout_execution_window;
   int      m_exhaustion_execution_window;

   // Advanced controls
   bool     m_state_recovery;
   bool     m_file_logging;

   // Private helper for HH:MM verification
   bool     IsValidTimeString(string time_str);

public:
   CIML_Config();
  ~CIML_Config();

   // Core lifecycle routines
   bool     Initialize();
   void     Deinitialize();
   
   // Validation and sanitization
   bool     ValidateParameters();

   // Getters matching exactly the requested properties
   long     GetMagicNumber()                       const { return m_magic_number; }
   bool     TradingEnabled()                       const { return m_trading_enabled; }
   bool     AllowLong()                            const { return m_allow_long; }
   bool     AllowShort()                           const { return m_allow_short; }
   string   AllowedSymbols()                       const { return m_allowed_symbols; }

   double   MaxRiskPerTradePercent()               const { return m_max_risk_per_trade_pct; }
   double   MaxDailyLossPercent()                  const { return m_max_daily_loss_pct; }
   int      MaxTradesPerDay()                      const { return m_max_trades_per_day; }
   int      MaxTradesPerSymbolPerDay()             const { return m_max_trades_per_symbol_per_day; }
   int      MaxOpenPositions()                     const { return m_max_open_positions; }

   int      MaxSpreadPointsGER40()                 const { return m_max_spread_points_ger40; }
   int      MaxSpreadPointsUS100()                 const { return m_max_spread_points_us100; }

   bool     UsePMOR()                              const { return m_use_pmor; }
   bool     UseTMV()                               const { return m_use_tmv; }
   bool     UseAMD()                               const { return m_use_amd; }
   bool     UseSAE()                               const { return m_use_sae; }
   bool     UseVWAPFilter()                        const { return m_use_vwap_filter; }

   string   LondonPMORStart()                      const { return m_london_pmor_start; }
   string   LondonPMOREnd()                        const { return m_london_pmor_end; }
   string   NewYorkPMORStart()                     const { return m_newyork_pmor_start; }
   string   NewYorkPMOREnd()                       const { return m_newyork_pmor_end; }
   int      BreakoutExecutionWindowMinutes()       const { return m_breakout_execution_window; }
   int      ExhaustionExecutionWindowMinutes()     const { return m_exhaustion_execution_window; }

   bool     IsStateRecoveryEnabled()               const { return m_state_recovery; }
   bool     IsFileLoggingEnabled()                 const { return m_file_logging; }
   ENUM_IML_MODULE_STATUS GetStatus()             const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_Config::CIML_Config() : m_status(IML_STATUS_UNINITIALIZED)
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_Config::~CIML_Config()
{
}

//+------------------------------------------------------------------+
//| Initialize Config Cache and Run Checks                           |
//+------------------------------------------------------------------+
bool CIML_Config::Initialize()
{
   m_status = IML_STATUS_INITIALIZING;
   
   m_magic_number                 = Inp_MagicNumber;
   m_trading_enabled              = Inp_TradingEnabled;
   m_allow_long                   = Inp_AllowLong;
   m_allow_short                  = Inp_AllowShort;
   m_allowed_symbols              = Inp_AllowedSymbols;

   m_max_risk_per_trade_pct       = Inp_MaxRiskPerTradePercent;
   m_max_daily_loss_pct           = Inp_MaxDailyLossPercent;
   m_max_trades_per_day           = Inp_MaxTradesPerDay;
   m_max_trades_per_symbol_per_day = Inp_MaxTradesPerSymbolPerDay;
   m_max_open_positions           = Inp_MaxOpenPositions;

   m_max_spread_points_ger40      = Inp_MaxSpreadPointsGER40;
   m_max_spread_points_us100      = Inp_MaxSpreadPointsUS100;

   m_use_pmor                     = Inp_UsePMOR;
   m_use_tmv                      = Inp_UseTMV;
   m_use_amd                      = Inp_UseAMD;
   m_use_sae                      = Inp_UseSAE;
   m_use_vwap_filter              = Inp_UseVWAPFilter;

   m_london_pmor_start            = Inp_LondonPMORStart;
   m_london_pmor_end              = Inp_LondonPMOREnd;
   m_newyork_pmor_start           = Inp_NewYorkPMORStart;
   m_newyork_pmor_end             = Inp_NewYorkPMOREnd;
   m_breakout_execution_window    = Inp_BreakoutExecutionWindow;
   m_exhaustion_execution_window  = Inp_ExhaustionExecutionWindow;

   m_state_recovery               = Inp_StateRecovery;
   m_file_logging                 = Inp_ForceFileLogging;

   if(!ValidateParameters())
   {
      m_status = IML_STATUS_FAILED;
      return false;
   }

   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Terminate Config Instance                                        |
//+------------------------------------------------------------------+
void CIML_Config::Deinitialize()
{
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Validate and Sanitize User Inputs                                |
//+------------------------------------------------------------------+
bool CIML_Config::ValidateParameters()
{
   // Validate Magic Number bounds
   if(m_magic_number < IML_MAGIC_MIN || m_magic_number > IML_MAGIC_MAX)
   {
      Print(IML_LOG_PREFIX, " CONFIG_ERR: Magic number out of bounds.");
      return false;
   }

   // Validate Risk Percent
   if(m_max_risk_per_trade_pct <= 0.0 || m_max_risk_per_trade_pct > 10.0)
   {
      Print(IML_LOG_PREFIX, " CONFIG_ERR: Max risk percentage must be in range (0.01% - 10.0%).");
      return false;
   }

   // Validate Daily Loss Limits
   if(m_max_daily_loss_pct <= 0.1 || m_max_daily_loss_pct > 50.0)
   {
      Print(IML_LOG_PREFIX, " CONFIG_ERR: Max daily loss percentage must be in range (0.1% - 50.0%).");
      return false;
   }

   // Validate integers are positive
   if(m_max_trades_per_day <= 0 || m_max_trades_per_symbol_per_day <= 0 || m_max_open_positions <= 0)
   {
      Print(IML_LOG_PREFIX, " CONFIG_ERR: Max trade parameters and open positions must be greater than zero.");
      return false;
   }

   // Validate spread controls
   if(m_max_spread_points_ger40 <= 0 || m_max_spread_points_us100 <= 0)
   {
      Print(IML_LOG_PREFIX, " CONFIG_ERR: Max spread points must be positive values.");
      return false;
   }

   // Validate execution windows
   if(m_breakout_execution_window <= 0 || m_exhaustion_execution_window <= 0)
   {
      Print(IML_LOG_PREFIX, " CONFIG_ERR: Execution windows must be positive integer minutes.");
      return false;
   }

   // Validate Session Time Formats
   if(!IsValidTimeString(m_london_pmor_start) || !IsValidTimeString(m_london_pmor_end))
   {
      Print(IML_LOG_PREFIX, " CONFIG_ERR: London session times must be formatted as HH:MM.");
      return false;
   }

   if(!IsValidTimeString(m_newyork_pmor_start) || !IsValidTimeString(m_newyork_pmor_end))
   {
      Print(IML_LOG_PREFIX, " CONFIG_ERR: New York session times must be formatted as HH:MM.");
      return false;
   }

   return true;
}

//+------------------------------------------------------------------+
//| Private helper for HH:MM validation                              |
//+------------------------------------------------------------------+
bool CIML_Config::IsValidTimeString(string time_str)
{
   if(StringLen(time_str) != 5) return false;
   if(StringSubstr(time_str, 2, 1) != ":") return false;
   
   int hour = (int)StringToInteger(StringSubstr(time_str, 0, 2));
   int minute = (int)StringToInteger(StringSubstr(time_str, 3, 2));
   
   return (hour >= 0 && hour < 24 && minute >= 0 && minute < 60);
}

#endif // IML_CONFIG_MQH
