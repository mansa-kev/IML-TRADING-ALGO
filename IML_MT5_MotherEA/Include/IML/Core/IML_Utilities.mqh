//+------------------------------------------------------------------+
//|                                                IML_Utilities.mqh |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_UTILITIES_MQH
#define IML_UTILITIES_MQH

#include "IML_Constants.mqh"
#include "IML_Types.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_Utilities                                             |
//| Multi-purpose mathematical and platform helper routines.         |
//+------------------------------------------------------------------+
class CIML_Utilities
{
public:
   // Comparison and Float Precision helpers
   static bool     EqualDoubles(double a, double b, double epsilon = 0.000001);
   static double   NormalizePrecision(double value, int digits);
   static double   NormalizePrice(string symbol, double price);
   static double   NormalizeLots(string symbol, double lots);

   // Trace ID Generator
   static string   GenerateTraceId();

   // Math helpers
   static double   SafeDiv(double numerator, double denominator, double fallback = 0.0);
   static double   Clamp(double value, double min_val, double max_val);
   static int      ClampInt(int value, int min_val, int max_val);
   static bool     IsFinite(double value);

   // Time conversions
   static datetime StringToTimeHelper(string time_str);
   static string   TimeToStringHelper(datetime time_val, int mode = TIME_DATE|TIME_MINUTES);
   static int      TimeToMinutesOfToday(datetime time_val);

   // String parser
   static int      ParseAllowedSymbols(string allowed_symbols_str, string &symbols_array[]);

   // Bar triggers
   static bool     IsNewBar(string symbol, ENUM_TIMEFRAMES period, datetime &last_bar_time);

   // Trade Math calculation utilities
   static double   CalculateLotSize(string symbol, double risk_pct, double sl_points, double account_equity);
};

//+------------------------------------------------------------------+
//| Compare doubles with high-precision tolerance                    |
//+------------------------------------------------------------------+
bool CIML_Utilities::EqualDoubles(double a, double b, double epsilon = 0.000001)
{
   return MathAbs(a - b) < epsilon;
}

//+------------------------------------------------------------------+
//| Standard rounding wrapping                                       |
//+------------------------------------------------------------------+
double CIML_Utilities::NormalizePrecision(double value, int digits)
{
   return NormalizeDouble(value, digits);
}

//+------------------------------------------------------------------+
//| Normalize Price to Symbol's Specific Digits                      |
//+------------------------------------------------------------------+
double CIML_Utilities::NormalizePrice(string symbol, double price)
{
   int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
   return NormalizeDouble(price, digits);
}

//+------------------------------------------------------------------+
//| Normalize Lots to Broker Specific Minimum, Maximum, and Steps    |
//+------------------------------------------------------------------+
double CIML_Utilities::NormalizeLots(string symbol, double lots)
{
   double min_lot = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
   double max_lot = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
   double lot_step = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);

   if(lot_step <= 0.0)
      return lots;

   double normalized = MathFloor(lots / lot_step) * lot_step;
   
   int step_digits = 2; // Default
   if(lot_step == 1.0) step_digits = 0;
   else if(lot_step == 0.1) step_digits = 1;
   else if(lot_step == 0.01) step_digits = 2;
   else if(lot_step == 0.001) step_digits = 3;
   
   normalized = NormalizeDouble(normalized, step_digits);

   if(normalized < min_lot) normalized = min_lot;
   if(normalized > max_lot) normalized = max_lot;

   return normalized;
}

//+------------------------------------------------------------------+
//| Generate Trace Identifier for telemetry auditing                 |
//+------------------------------------------------------------------+
string CIML_Utilities::GenerateTraceId()
{
   uint ticks = GetTickCount();
   int rand_val1 = MathRand();
   int rand_val2 = MathRand();
   datetime now = TimeCurrent();
   return StringFormat("TX-%010ld-%04X-%04X", (long)now, rand_val1, rand_val2);
}

//+------------------------------------------------------------------+
//| Safe Division Helper avoiding Div-by-Zero errors                 |
//+------------------------------------------------------------------+
double CIML_Utilities::SafeDiv(double numerator, double denominator, double fallback = 0.0)
{
   if(MathAbs(denominator) < 1e-12)
      return fallback;
   return numerator / denominator;
}

//+------------------------------------------------------------------+
//| Clamp value between boundaries (Double version)                 |
//+------------------------------------------------------------------+
double CIML_Utilities::Clamp(double value, double min_val, double max_val)
{
   if(value < min_val) return min_val;
   if(value > max_val) return max_val;
   return value;
}

//+------------------------------------------------------------------+
//| Clamp value between boundaries (Integer version)                |
//+------------------------------------------------------------------+
int CIML_Utilities::ClampInt(int value, int min_val, int max_val)
{
   if(value < min_val) return min_val;
   if(value > max_val) return max_val;
   return value;
}

//+------------------------------------------------------------------+
//| Validate double for basic finite/valid numbers                   |
//+------------------------------------------------------------------+
bool CIML_Utilities::IsFinite(double value)
{
   if(!MathIsValidNumber(value))
      return false;
   if(value == double(1.0/0.0) || value == double(-1.0/0.0))
      return false;
   return true;
}

//+------------------------------------------------------------------+
//| Convert String to datetime                                       |
//+------------------------------------------------------------------+
datetime CIML_Utilities::StringToTimeHelper(string time_str)
{
   return StringToTime(time_str);
}

//+------------------------------------------------------------------+
//| Convert datetime to formatted String                             |
//+------------------------------------------------------------------+
string CIML_Utilities::TimeToStringHelper(datetime time_val, int mode = TIME_DATE|TIME_MINUTES)
{
   return TimeToString(time_val, mode);
}

//+------------------------------------------------------------------+
//| Extract minutes elapsed since start of the broker day            |
//+------------------------------------------------------------------+
int CIML_Utilities::TimeToMinutesOfToday(datetime time_val)
{
   MqlDateTime dt;
   TimeToStruct(time_val, dt);
   return (dt.hour * 60) + dt.min;
}

//+------------------------------------------------------------------+
//| Parse AllowedSymbols string to clean dynamic array of strings    |
//+------------------------------------------------------------------+
int CIML_Utilities::ParseAllowedSymbols(string allowed_symbols_str, string &symbols_array[])
{
   ArrayFree(symbols_array);
   string trimmed = allowed_symbols_str;
   StringReplace(trimmed, " ", ""); // Remove spaces
   
   string sep = ",";
   ushort u_sep = StringGetCharacter(sep, 0);
   int split_count = StringSplit(trimmed, u_sep, symbols_array);
   
   // Clean up any empty entries
   int valid_count = 0;
   for(int i = 0; i < split_count; i++)
   {
      if(StringLen(symbols_array[i]) > 0)
      {
         symbols_array[valid_count] = symbols_array[i];
         valid_count++;
      }
   }
   ArrayResize(symbols_array, valid_count);
   return valid_count;
}

//+------------------------------------------------------------------+
//| Checks if a new candle has opened for specified timeframe        |
//+------------------------------------------------------------------+
bool CIML_Utilities::IsNewBar(string symbol, ENUM_TIMEFRAMES period, datetime &last_bar_time)
{
   datetime current_bar_time = (datetime)SeriesInfoInteger(symbol, period, SERIES_LASTBAR_DATE);
   if(current_bar_time == 0)
   {
      return false; // Error loading series data
   }

   if(current_bar_time != last_bar_time)
   {
      last_bar_time = current_bar_time;
      return true;
   }

   return false;
}

//+------------------------------------------------------------------+
//| High-fidelity Lot Size Risk Equation                             |
//+------------------------------------------------------------------+
double CIML_Utilities::CalculateLotSize(string symbol, double risk_pct, double sl_points, double account_equity)
{
   if(sl_points <= 0.0)
      return 0.0;

   double risk_capital = account_equity * (risk_pct / 100.0);
   double tick_value = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE);
   double tick_size = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
   double point = SymbolInfoDouble(symbol, SYMBOL_POINT);

   if(tick_size == 0.0 || point == 0.0)
      return 0.0;

   // Convert points to steps
   double step_size = sl_points * (tick_size / point);
   if(step_size <= 0.0)
      return 0.0;

   // Calculated raw lot sizes
   double lot = risk_capital / (step_size * tick_value);

   return NormalizeLots(symbol, lot);
}

#endif // IML_UTILITIES_MQH
