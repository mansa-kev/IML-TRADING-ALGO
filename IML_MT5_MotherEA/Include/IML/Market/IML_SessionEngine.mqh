//+------------------------------------------------------------------+
//|                                           IML_SessionEngine.mqh  |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_SESSION_ENGINE_MQH
#define IML_SESSION_ENGINE_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"
#include "../Core/IML_Config.mqh"
#include "../Core/IML_Utilities.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_SessionEngine                                         |
//| Clock validation engine for specific session execution windows.  |
//+------------------------------------------------------------------+
class CIML_SessionEngine
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   CIML_Config*           m_config;
   
   // Session definitions in broker local hours
   int                    m_asian_start,  m_asian_end;
   int                    m_london_start, m_london_end;
   int                    m_ny_start,     m_ny_end;

   int                    ParseTimeToMinutes(string time_str);

public:
   CIML_SessionEngine();
  ~CIML_SessionEngine();

   bool     Initialize(CIML_Config* config);
   void     Deinitialize();

   // Checking validation states
   bool     IsTradingAllowed();
   bool     IsAsianSessionActive();
   bool     IsLondonSessionActive();
   bool     IsNYSessionActive();
   
   ENUM_IML_SESSION_STATE GetCurrentSessionState();

   // PMOR Specific Windows
   bool     IsPMORBuildingWindow(SessionType session, datetime time_val);
   bool     IsPMORExecutionWindow(SessionType session, datetime time_val);
   bool     IsSymbolSessionAllowed(string symbol, SessionType session);
   datetime GetPMORLockTime(SessionType session, datetime time_val);

   int      GetLondonStartHour() const { return m_london_start; }
   int      GetNYStartHour() const { return m_ny_start; }

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_SessionEngine::CIML_SessionEngine() : m_status(IML_STATUS_UNINITIALIZED),
                                           m_config(NULL),
                                           m_asian_start(0), m_asian_end(9),
                                           m_london_start(8), m_london_end(17),
                                           m_ny_start(13), m_ny_end(22)
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_SessionEngine::~CIML_SessionEngine()
{
}

//+------------------------------------------------------------------+
//| Initialize default session timings                               |
//+------------------------------------------------------------------+
bool CIML_SessionEngine::Initialize(CIML_Config* config)
{
   m_status = IML_STATUS_INITIALIZING;
   m_config = config;

   // Setup default times (can also be read from external structures)
   m_asian_start  = 0;  m_asian_end  = 9;
   m_london_start = 8;  m_london_end = 17;
   m_ny_start     = 13; m_ny_end     = 22;

   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Terminate Session Engine                                         |
//+------------------------------------------------------------------+
void CIML_SessionEngine::Deinitialize()
{
   m_config = NULL;
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Main entry filter validator                                      |
//+------------------------------------------------------------------+
bool CIML_SessionEngine::IsTradingAllowed()
{
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);

   // Prevent weekend executions (Saturday = 6, Sunday = 0)
   if(dt.day_of_week == 0 || dt.day_of_week == 6)
   {
      return false;
   }

   // Avoid high volatility friday closing periods (after 20:00)
   if(dt.day_of_week == 5 && dt.hour >= 20)
   {
      return false;
   }

   return true;
}

//+------------------------------------------------------------------+
//| Check if Asian hours are active                                  |
//+------------------------------------------------------------------+
bool CIML_SessionEngine::IsAsianSessionActive()
{
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   return (dt.hour >= m_asian_start && dt.hour < m_asian_end);
}

//+------------------------------------------------------------------+
//| Check if London hours are active                                 |
//+------------------------------------------------------------------+
bool CIML_SessionEngine::IsLondonSessionActive()
{
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   return (dt.hour >= m_london_start && dt.hour < m_london_end);
}

//+------------------------------------------------------------------+
//| Check if New York hours are active                               |
//+------------------------------------------------------------------+
bool CIML_SessionEngine::IsNYSessionActive()
{
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   return (dt.hour >= m_ny_start && dt.hour < m_ny_end);
}

//+------------------------------------------------------------------+
//| Resolve combined state enum                                      |
//+------------------------------------------------------------------+
ENUM_IML_SESSION_STATE CIML_SessionEngine::GetCurrentSessionState()
{
   if(!IsTradingAllowed())
   {
      return IML_SESSION_CLOSED;
   }

   // Session overlaps or simple mapping
   if(IsLondonSessionActive() || IsNYSessionActive() || IsAsianSessionActive())
   {
      return IML_SESSION_ACTIVE;
   }

   return IML_SESSION_PRE_OPEN;
}

//+------------------------------------------------------------------+
//| Helper to parse time string into minutes from midnight           |
//+------------------------------------------------------------------+
int CIML_SessionEngine::ParseTimeToMinutes(string time_str)
{
   if(StringLen(time_str) != 5) return 0;
   int hour = (int)StringToInteger(StringSubstr(time_str, 0, 2));
   int minute = (int)StringToInteger(StringSubstr(time_str, 3, 2));
   return (hour * 60) + minute;
}

//+------------------------------------------------------------------+
//| Checks if time is inside the building window of specific session  |
//+------------------------------------------------------------------+
bool CIML_SessionEngine::IsPMORBuildingWindow(SessionType session, datetime time_val)
{
   if(!IsTradingAllowed()) return false;
   if(m_config == NULL) return false;

   int minutes_today = CIML_Utilities::TimeToMinutesOfToday(time_val);
   
   if(session == SESSION_LONDON)
   {
      int start = ParseTimeToMinutes(m_config->LondonPMORStart());
      int end = ParseTimeToMinutes(m_config->LondonPMOREnd());
      return (minutes_today >= start && minutes_today < end);
   }
   else if(session == SESSION_NEWYORK)
   {
      int start = ParseTimeToMinutes(m_config->NewYorkPMORStart());
      int end = ParseTimeToMinutes(m_config->NewYorkPMOREnd());
      return (minutes_today >= start && minutes_today < end);
   }
   
   return false;
}

//+------------------------------------------------------------------+
//| Checks if time is inside the execution window of specific session |
//+------------------------------------------------------------------+
bool CIML_SessionEngine::IsPMORExecutionWindow(SessionType session, datetime time_val)
{
   if(!IsTradingAllowed()) return false;
   if(m_config == NULL) return false;

   int minutes_today = CIML_Utilities::TimeToMinutesOfToday(time_val);
   int max_dur = MathMax(m_config->BreakoutExecutionWindowMinutes(), m_config->ExhaustionExecutionWindowMinutes());
   
   if(session == SESSION_LONDON)
   {
      int end = ParseTimeToMinutes(m_config->LondonPMOREnd());
      return (minutes_today >= end && minutes_today < (end + max_dur));
   }
   else if(session == SESSION_NEWYORK)
   {
      int end = ParseTimeToMinutes(m_config->NewYorkPMOREnd());
      return (minutes_today >= end && minutes_today < (end + max_dur));
   }
   
   return false;
}

//+------------------------------------------------------------------+
//| Verify symbol-specific session eligibility                       |
//+------------------------------------------------------------------+
bool CIML_SessionEngine::IsSymbolSessionAllowed(string symbol, SessionType session)
{
   string sym_upper = symbol;
   StringToUpper(sym_upper);
   
   bool is_ger40 = (StringFind(sym_upper, "GER40") != -1 || StringFind(sym_upper, "DE40") != -1 || StringFind(sym_upper, "DAX") != -1 || StringFind(sym_upper, "GERMANY40") != -1);
   bool is_us100 = (StringFind(sym_upper, "US100") != -1 || StringFind(sym_upper, "NAS100") != -1 || StringFind(sym_upper, "NASDAQ100") != -1 || StringFind(sym_upper, "USTEC") != -1 || StringFind(sym_upper, "NDX") != -1);
   
   if(is_ger40)
   {
      return (session == SESSION_LONDON);
   }
   if(is_us100)
   {
      return (session == SESSION_NEWYORK);
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| Compute precise range lock/end timestamp today                  |
//+------------------------------------------------------------------+
datetime CIML_SessionEngine::GetPMORLockTime(SessionType session, datetime time_val)
{
   if(m_config == NULL) return 0;
   
   MqlDateTime dt;
   TimeToStruct(time_val, dt);
   
   string end_str = (session == SESSION_LONDON) ? m_config->LondonPMOREnd() : m_config->NewYorkPMOREnd();
   dt.hour = (int)StringToInteger(StringSubstr(end_str, 0, 2));
   dt.min = (int)StringToInteger(StringSubstr(end_str, 3, 2));
   dt.sec = 0;
   
   return StructToTime(dt);
}

#endif // IML_SESSION_ENGINE_MQH
