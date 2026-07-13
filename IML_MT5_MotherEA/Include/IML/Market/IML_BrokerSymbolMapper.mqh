//+------------------------------------------------------------------+
//|                                     IML_BrokerSymbolMapper.mqh   |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_BROKER_SYMBOL_MAPPER_MQH
#define IML_BROKER_SYMBOL_MAPPER_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"
#include "../Core/IML_Utilities.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_BrokerSymbolMapper                                    |
//| Standardizes broker-specific symbol naming conventions.          |
//+------------------------------------------------------------------+
class CIML_BrokerSymbolMapper
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   string                 m_prefixes[];
   string                 m_suffixes[];
   SymbolProfile          m_profiles[];

   bool     IsAliasMatch(string broker_symbol_raw, string logical_symbol);

public:
   CIML_BrokerSymbolMapper();
  ~CIML_BrokerSymbolMapper();

   bool     Initialize();
   void     Deinitialize();

   // Translation routines
   string   GetStandardSymbol(string broker_symbol);
   string   GetBrokerSymbol(string standard_symbol);
   bool     ValidateSymbolExistence(string symbol);

   // Multi-Symbol resolution routines
   bool     ResolveSymbols(string allowedSymbols);
   bool     GetProfile(string logicalSymbol, SymbolProfile &profile);
   bool     IsTradable(string logicalSymbol);

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_BrokerSymbolMapper::CIML_BrokerSymbolMapper() : m_status(IML_STATUS_UNINITIALIZED)
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_BrokerSymbolMapper::~CIML_BrokerSymbolMapper()
{
}

//+------------------------------------------------------------------+
//| Initialize Suffix/Prefix configurations                          |
//+------------------------------------------------------------------+
bool CIML_BrokerSymbolMapper::Initialize()
{
   m_status = IML_STATUS_INITIALIZING;

   // Setup common broker symbol variants
   ArrayResize(m_prefixes, 2);
   m_prefixes[0] = "m_";
   m_prefixes[1] = "t_";

   ArrayResize(m_suffixes, 4);
   m_suffixes[0] = ".pro";
   m_suffixes[1] = ".ecn";
   m_suffixes[2] = ".raw";
   m_suffixes[3] = "_m";

   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Deinitialize mapper properties                                   |
//+------------------------------------------------------------------+
void CIML_BrokerSymbolMapper::Deinitialize()
{
   ArrayFree(m_prefixes);
   ArrayFree(m_suffixes);
   ArrayFree(m_profiles);
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Cleans suffixes and prefixes to extract standard ISO names       |
//+------------------------------------------------------------------+
string CIML_BrokerSymbolMapper::GetStandardSymbol(string broker_symbol)
{
   string cleaned = broker_symbol;
   
   // Trim prefixes
   for(int i = 0; i < ArraySize(m_prefixes); i++)
   {
      if(StringFind(cleaned, m_prefixes[i]) == 0)
      {
         cleaned = StringSubstr(cleaned, StringLen(m_prefixes[i]));
         break;
      }
   }

   // Trim suffixes
   for(int i = 0; i < ArraySize(m_suffixes); i++)
   {
      int pos = StringFind(cleaned, m_suffixes[i]);
      if(pos != -1 && pos == (StringLen(cleaned) - StringLen(m_suffixes[i])))
      {
         cleaned = StringSubstr(cleaned, 0, pos);
         break;
      }
   }

   return cleaned;
}

//+------------------------------------------------------------------+
//| Appends active prefix/suffix according to available broker symbols|
//+------------------------------------------------------------------+
string CIML_BrokerSymbolMapper::GetBrokerSymbol(string standard_symbol)
{
   // Query current market watch symbols
   int total_symbols = SymbolsTotal(false);
   for(int i = 0; i < total_symbols; i++)
   {
      string current_symbol = SymbolName(i, false);
      if(GetStandardSymbol(current_symbol) == standard_symbol)
      {
         return current_symbol;
      }
   }
   
   return standard_symbol; // Fallback
}

//+------------------------------------------------------------------+
//| Check if symbol is actually queryable on broker terminal         |
//+------------------------------------------------------------------+
bool CIML_BrokerSymbolMapper::ValidateSymbolExistence(string symbol)
{
   bool selected = SymbolSelect(symbol, true);
   return selected;
}

//+------------------------------------------------------------------+
//| Check if a broker symbol is an alias match for logical symbol    |
//+------------------------------------------------------------------+
bool CIML_BrokerSymbolMapper::IsAliasMatch(string broker_symbol_raw, string logical_symbol)
{
   string b_upper = broker_symbol_raw;
   StringToUpper(b_upper);
   
   string l_upper = logical_symbol;
   StringToUpper(l_upper);
   
   // Also get standard cleaned broker symbol
   string b_cleaned = GetStandardSymbol(broker_symbol_raw);
   StringToUpper(b_cleaned);
   
   if(l_upper == "GER40")
   {
      string aliases[] = {"GER40", "DE40", "DAX", "DAX40", "GERMANY40", "GER40.CASH", "DE40.CASH", "GER40M", "DE40M"};
      for(int i = 0; i < ArraySize(aliases); i++)
      {
         if(b_upper == aliases[i] || b_cleaned == aliases[i])
            return true;
      }
   }
   else if(l_upper == "US100")
   {
      string aliases[] = {"US100", "NAS100", "NASDAQ100", "USTEC", "NDX", "US100.CASH", "NAS100.CASH", "USTECM"};
      for(int i = 0; i < ArraySize(aliases); i++)
      {
         if(b_upper == aliases[i] || b_cleaned == aliases[i])
            return true;
      }
   }
   else
   {
      if(b_upper == l_upper || b_cleaned == l_upper)
         return true;
   }
   return false;
}

//+------------------------------------------------------------------+
//| Multi-Symbol resolution from allowedSymbols string               |
//+------------------------------------------------------------------+
bool CIML_BrokerSymbolMapper::ResolveSymbols(string allowedSymbols)
{
   m_status = IML_STATUS_INITIALIZING;
   ArrayFree(m_profiles);
   
   string allowed_array[];
   int total_allowed = CIML_Utilities::ParseAllowedSymbols(allowedSymbols, allowed_array);
   if(total_allowed <= 0)
   {
      Print(IML_LOG_PREFIX, " MAPPER_ERR: No allowed symbols specified in config.");
      m_status = IML_STATUS_FAILED;
      return false;
   }
   
   int resolved_count = 0;
   
   for(int i = 0; i < total_allowed; i++)
   {
      string logical = allowed_array[i];
      string resolved_broker_symbol = "";
      
      // 1. Scan Market Watch first
      int mw_total = SymbolsTotal(true);
      for(int j = 0; j < mw_total; j++)
      {
         string current = SymbolName(j, true);
         if(IsAliasMatch(current, logical))
         {
            resolved_broker_symbol = current;
            break;
         }
      }
      
      // 2. If not found, scan all terminal symbols
      if(resolved_broker_symbol == "")
      {
         int all_total = SymbolsTotal(false);
         for(int j = 0; j < all_total; j++)
         {
            string current = SymbolName(j, false);
            if(IsAliasMatch(current, logical))
            {
               // Select the symbol in Market Watch so we can trade it
               if(SymbolSelect(current, true))
               {
                  resolved_broker_symbol = current;
                  break;
               }
            }
         }
      }
      
      // 3. If resolved, populate the profile and validate tradability
      if(resolved_broker_symbol != "")
      {
         // Fetch properties and populate profile
         SymbolProfile profile;
         profile.logical_symbol = logical;
         profile.broker_symbol = resolved_broker_symbol;
         profile.digits = (int)SymbolInfoInteger(resolved_broker_symbol, SYMBOL_DIGITS);
         profile.point = SymbolInfoDouble(resolved_broker_symbol, SYMBOL_POINT);
         profile.tick_size = SymbolInfoDouble(resolved_broker_symbol, SYMBOL_TRADE_TICK_SIZE);
         profile.tick_value = SymbolInfoDouble(resolved_broker_symbol, SYMBOL_TRADE_TICK_VALUE);
         profile.volume_min = SymbolInfoDouble(resolved_broker_symbol, SYMBOL_VOLUME_MIN);
         profile.volume_max = SymbolInfoDouble(resolved_broker_symbol, SYMBOL_VOLUME_MAX);
         profile.volume_step = SymbolInfoDouble(resolved_broker_symbol, SYMBOL_VOLUME_STEP);
         profile.contract_size = SymbolInfoDouble(resolved_broker_symbol, SYMBOL_TRADE_CONTRACT_SIZE);
         profile.stops_level = (int)SymbolInfoInteger(resolved_broker_symbol, SYMBOL_TRADE_STOPS_LEVEL);
         profile.freeze_level = (int)SymbolInfoInteger(resolved_broker_symbol, SYMBOL_TRADE_FREEZE_LEVEL);
         profile.spread = (int)SymbolInfoInteger(resolved_broker_symbol, SYMBOL_SPREAD);
         
         // Add to m_profiles
         int current_size = ArraySize(m_profiles);
         ArrayResize(m_profiles, current_size + 1);
         m_profiles[current_size] = profile;
         resolved_count++;
         
         Print(IML_LOG_PREFIX, " MAPPER: Resolved logical symbol '", logical, "' to broker symbol '", resolved_broker_symbol, "'.");
      }
      else
      {
         Print(IML_LOG_PREFIX, " MAPPER_WARN: Could not resolve logical symbol '", logical, "' to any broker symbol.");
      }
   }
   
   if(resolved_count == 0)
   {
      Print(IML_LOG_PREFIX, " MAPPER_ERR: No valid symbols could be resolved. Full initialization halted.");
      m_status = IML_STATUS_FAILED;
      return false;
   }
   
   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Get the stored profile of a resolved logical symbol               |
//+------------------------------------------------------------------+
bool CIML_BrokerSymbolMapper::GetProfile(string logicalSymbol, SymbolProfile &profile)
{
   string upper_logical = logicalSymbol;
   StringToUpper(upper_logical);
   
   int total = ArraySize(m_profiles);
   for(int i = 0; i < total; i++)
   {
      string p_logical = m_profiles[i].logical_symbol;
      StringToUpper(p_logical);
      if(p_logical == upper_logical)
      {
         profile = m_profiles[i];
         // Refresh dynamic/realtime properties of profile like spread
         profile.spread = (int)SymbolInfoInteger(profile.broker_symbol, SYMBOL_SPREAD);
         return true;
      }
   }
   return false;
}

//+------------------------------------------------------------------+
//| Check if logical symbol is tradable on current broker terminal   |
//+------------------------------------------------------------------+
bool CIML_BrokerSymbolMapper::IsTradable(string logicalSymbol)
{
   SymbolProfile profile;
   if(!GetProfile(logicalSymbol, profile))
      return false;
      
   long trade_mode = SymbolInfoInteger(profile.broker_symbol, SYMBOL_TRADE_MODE);
   if(trade_mode == SYMBOL_TRADE_MODE_DISABLED)
      return false;
      
   return true;
}

#endif // IML_BROKER_SYMBOL_MAPPER_MQH
