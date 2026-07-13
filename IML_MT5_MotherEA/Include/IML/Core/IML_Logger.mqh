//+------------------------------------------------------------------+
//|                                                   IML_Logger.mqh |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_LOGGER_MQH
#define IML_LOGGER_MQH

#include "IML_Constants.mqh"
#include "IML_Types.mqh"

enum ENUM_IML_LOG_LEVEL
{
   IML_LOG_DEBUG      = 0,
   IML_LOG_INFO       = 1,
   IML_LOG_WARN       = 2,
   IML_LOG_ERROR      = 3,
   IML_LOG_TRADE      = 4,
   IML_LOG_RISK       = 5,
   IML_LOG_SIGNAL     = 6,
   IML_LOG_GOVERNANCE = 7
};

struct LogThrottleEntry
{
   string   key;
   datetime last_time;
};

//+------------------------------------------------------------------+
//| CLASS CIML_Logger                                                |
//| Multi-target Logger with dynamic file rotations and throttling.  |
//+------------------------------------------------------------------+
class CIML_Logger
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   ENUM_IML_LOG_LEVEL     m_level;
   int                    m_file_handle;
   string                 m_file_name;
   bool                   m_file_logging;

   LogThrottleEntry       m_throttles[];

   string                 GetLevelString(ENUM_IML_LOG_LEVEL level);
   bool                   IsThrottled(string key, int seconds);

public:
   CIML_Logger();
  ~CIML_Logger();

   bool     Initialize(string filename, ENUM_IML_LOG_LEVEL level, bool enable_file_write);
   void     Deinitialize();

   // Write operations
   void     Log(ENUM_IML_LOG_LEVEL level, string tag, string message);
   void     Debug(string tag, string message) { Log(IML_LOG_DEBUG, tag, message); }
   void     Info(string tag, string message)  { Log(IML_LOG_INFO, tag, message); }
   void     Warn(string tag, string message)  { Log(IML_LOG_WARN, tag, message); }
   void     Error(string tag, string message) { Log(IML_LOG_ERROR, tag, message); }
   void     Trade(string tag, string message) { Log(IML_LOG_TRADE, tag, message); }
   void     Risk(string tag, string message)  { Log(IML_LOG_RISK, tag, message); }
   void     Signal(string tag, string message) { Log(IML_LOG_SIGNAL, tag, message); }
   void     Governance(string tag, string message) { Log(IML_LOG_GOVERNANCE, tag, message); }

   // Throttled logging helpers
   void     LogThrottled(ENUM_IML_LOG_LEVEL level, string tag, string message, int seconds, string key = "");
   void     DebugThrottled(string tag, string message, int seconds, string key = "") { LogThrottled(IML_LOG_DEBUG, tag, message, seconds, key); }
   void     InfoThrottled(string tag, string message, int seconds, string key = "")  { LogThrottled(IML_LOG_INFO, tag, message, seconds, key); }
   void     WarnThrottled(string tag, string message, int seconds, string key = "")  { LogThrottled(IML_LOG_WARN, tag, message, seconds, key); }
   void     ErrorThrottled(string tag, string message, int seconds, string key = "") { LogThrottled(IML_LOG_ERROR, tag, message, seconds, key); }
   void     TradeThrottled(string tag, string message, int seconds, string key = "") { LogThrottled(IML_LOG_TRADE, tag, message, seconds, key); }
   void     RiskThrottled(string tag, string message, int seconds, string key = "")  { LogThrottled(IML_LOG_RISK, tag, message, seconds, key); }
   void     SignalThrottled(string tag, string message, int seconds, string key = "") { LogThrottled(IML_LOG_SIGNAL, tag, message, seconds, key); }
   void     GovernanceThrottled(string tag, string message, int seconds, string key = "") { LogThrottled(IML_LOG_GOVERNANCE, tag, message, seconds, key); }

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_Logger::CIML_Logger() : m_status(IML_STATUS_UNINITIALIZED),
                             m_level(IML_LOG_INFO),
                             m_file_handle(INVALID_HANDLE),
                             m_file_name(""),
                             m_file_logging(false)
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_Logger::~CIML_Logger()
{
   Deinitialize();
}

//+------------------------------------------------------------------+
//| Initialize Log Streams                                           |
//+------------------------------------------------------------------+
bool CIML_Logger::Initialize(string filename, ENUM_IML_LOG_LEVEL level, bool enable_file_write)
{
   m_status = IML_STATUS_INITIALIZING;
   m_level = level;
   m_file_logging = enable_file_write;

   if(m_file_logging)
   {
      m_file_name = "IML/logs/" + filename + "_" + TimeToString(TimeCurrent(), TIME_DATE) + ".log";
      // Open in write/share mode
      m_file_handle = FileOpen(m_file_name, FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
      if(m_file_handle == INVALID_HANDLE)
      {
         Print(IML_LOG_PREFIX, " LOGGER_ERR: Failed to create log file: ", m_file_name, " Error: ", GetLastError());
         m_file_logging = false; // Fallback to terminal only
      }
   }

   m_status = IML_STATUS_READY;
   Info("LOGGER_BOOT", "Diagnostic Logger Initialized. Active file: " + (m_file_logging ? m_file_name : "TERMINAL ONLY"));
   return true;
}

//+------------------------------------------------------------------+
//| Terminate File Handles                                           |
//+------------------------------------------------------------------+
void CIML_Logger::Deinitialize()
{
   if(m_file_handle != INVALID_HANDLE)
   {
      Info("LOGGER_SHUTDOWN", "Closing diagnostic file streams.");
      FileClose(m_file_handle);
      m_file_handle = INVALID_HANDLE;
   }
   ArrayFree(m_throttles);
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Format levels as string                                          |
//+------------------------------------------------------------------+
string CIML_Logger::GetLevelString(ENUM_IML_LOG_LEVEL level)
{
   switch(level)
   {
      case IML_LOG_DEBUG:      return "DEBUG";
      case IML_LOG_INFO:       return "INFO";
      case IML_LOG_WARN:       return "WARN";
      case IML_LOG_ERROR:      return "ERROR";
      case IML_LOG_TRADE:      return "TRADE";
      case IML_LOG_RISK:       return "RISK";
      case IML_LOG_SIGNAL:     return "SIGNAL";
      case IML_LOG_GOVERNANCE: return "GOVERNANCE";
      default:                 return "UNKNOWN";
   }
}

//+------------------------------------------------------------------+
//| Core log writing dispatcher                                      |
//+------------------------------------------------------------------+
void CIML_Logger::Log(ENUM_IML_LOG_LEVEL level, string tag, string message)
{
   if(level < m_level)
      return;

   string time_str = TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS);
   string log_line = StringFormat("[%s] [%s] [%s] %s", time_str, GetLevelString(level), tag, message);

   // 1. Output to MetaTrader Terminal log
   Print(IML_LOG_PREFIX, " ", log_line);

   // 2. Output to persistent file log
   if(m_file_logging && m_file_handle != INVALID_HANDLE)
   {
      FileWrite(m_file_handle, log_line);
      // Flush immediately to secure writing on unexpected failures
      FileFlush(m_file_handle);
   }
}

//+------------------------------------------------------------------+
//| Throttled log writer                                             |
//+------------------------------------------------------------------+
void CIML_Logger::LogThrottled(ENUM_IML_LOG_LEVEL level, string tag, string message, int seconds, string key = "")
{
   string throttle_key = (key == "") ? tag : key;
   if(IsThrottled(throttle_key, seconds))
      return;

   Log(level, tag, message);
}

//+------------------------------------------------------------------+
//| Throttle check helper                                            |
//+------------------------------------------------------------------+
bool CIML_Logger::IsThrottled(string key, int seconds)
{
   datetime now = TimeCurrent();
   int total = ArraySize(m_throttles);
   for(int i = 0; i < total; i++)
   {
      if(m_throttles[i].key == key)
      {
         if(now - m_throttles[i].last_time < seconds)
         {
            return true;
         }
         m_throttles[i].last_time = now;
         return false;
      }
   }

   ArrayResize(m_throttles, total + 1);
   m_throttles[total].key = key;
   m_throttles[total].last_time = now;
   return false;
}

#endif // IML_LOGGER_MQH
