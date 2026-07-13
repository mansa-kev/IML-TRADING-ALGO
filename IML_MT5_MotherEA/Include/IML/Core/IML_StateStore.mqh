//+------------------------------------------------------------------+
//|                                               IML_StateStore.mqh |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_STATE_STORE_MQH
#define IML_STATE_STORE_MQH

#include "IML_Constants.mqh"
#include "IML_Types.mqh"

//+------------------------------------------------------------------+
//| Private state structures                                         |
//+------------------------------------------------------------------+
struct SymbolState
{
   string    symbol;
   PMORRange pmor;
   datetime  last_trade_time;
};

//+------------------------------------------------------------------+
//| CLASS CIML_StateStore                                            |
//| Preserves runtime parameters, drawdowns, and counts.             |
//+------------------------------------------------------------------+
class CIML_StateStore
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   IML_RuntimeState       m_state;
   string                 m_state_file_path;

   // Session & Realized PnL State
   ENUM_IML_SESSION_STATE m_session_state;
   double                 m_daily_realized_pnl;

   // Symbol-specific States (PMOR, Last trade time)
   SymbolState            m_symbol_states[];

   // Active Signals and Positions
   SignalCandidate        m_active_signals[];
   ManagedPosition        m_active_positions[];

   // Private helper serialization functions
   void     WriteString(int handle, string str);
   string   ReadString(int handle);
   void     WritePMORRange(int handle, const PMORRange &pmor);
   void     ReadPMORRange(int handle, PMORRange &pmor);
   void     WriteSymbolState(int handle, const SymbolState &state);
   void     ReadSymbolState(int handle, SymbolState &state);
   void     WriteSignalCandidate(int handle, const SignalCandidate &sig);
   void     ReadSignalCandidate(int handle, SignalCandidate &sig);
   void     WriteManagedPosition(int handle, const ManagedPosition &pos);
   void     ReadManagedPosition(int handle, ManagedPosition &pos);

   // Day Rollover check
   void     CheckDayRollover();

   // Internal helper to find/create symbol state
   int      GetOrCreateSymbolStateIndex(string symbol);

public:
   CIML_StateStore();
  ~CIML_StateStore();

   bool     Initialize(bool enable_recovery);
   void     Deinitialize();

   // Disk persistence
   bool     SaveState();
   bool     LoadState();

   // Core Getters & Mutators
   IML_RuntimeState GetState();
   
   void     ResetDailyMetrics(double starting_equity);
   void     UpdateEquityDrawdown(double current_equity);
   void     IncrementTradeCount();
   void     SetKillSwitch(bool active);

   // Session Getters & Setters
   ENUM_IML_SESSION_STATE GetSessionState() { CheckDayRollover(); return m_session_state; }
   void     SetSessionState(ENUM_IML_SESSION_STATE state) { CheckDayRollover(); m_session_state = state; SaveState(); }

   // PnL Getters & Setters
   double   GetDailyRealizedPnL() { CheckDayRollover(); return m_daily_realized_pnl; }
   void     SetDailyRealizedPnL(double pnl) { CheckDayRollover(); m_daily_realized_pnl = pnl; SaveState(); }
   void     AddDailyRealizedPnL(double profit) { CheckDayRollover(); m_daily_realized_pnl += profit; SaveState(); }

   // PMOR & Last trade time
   bool     GetPMORRange(string symbol, PMORRange &range);
   void     SetPMORRange(string symbol, const PMORRange &range);
   datetime GetLastTradeTime(string symbol);
   void     SetLastTradeTime(string symbol, datetime time);

   // Active Signals
   int      GetActiveSignalsCount() { return ArraySize(m_active_signals); }
   bool     GetActiveSignal(int index, SignalCandidate &signal);
   void     AddActiveSignal(const SignalCandidate &signal);
   void     ClearActiveSignals() { ArrayFree(m_active_signals); SaveState(); }
   void     RemoveActiveSignal(string traceId);

   // Active Positions
   int      GetActivePositionsCount() { return ArraySize(m_active_positions); }
   bool     GetActivePosition(int index, ManagedPosition &pos);
   void     AddActivePosition(const ManagedPosition &pos);
   void     UpdateActivePosition(const ManagedPosition &pos);
   void     RemoveActivePosition(ulong ticket);
   
   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_StateStore::CIML_StateStore() : m_status(IML_STATUS_UNINITIALIZED),
                                     m_state_file_path("IML/state/runtime_state.bin"),
                                     m_session_state(IML_SESSION_CLOSED),
                                     m_daily_realized_pnl(0.0)
{
   ZeroMemory(m_state);
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_StateStore::~CIML_StateStore()
{
   Deinitialize();
}

//+------------------------------------------------------------------+
//| Initialize System State                                          |
//+------------------------------------------------------------------+
bool CIML_StateStore::Initialize(bool enable_recovery)
{
   m_status = IML_STATUS_INITIALIZING;
   
   bool loaded = false;
   if(enable_recovery)
   {
      loaded = LoadState();
   }

   if(!loaded)
   {
      // Setup fresh default stats
      m_session_state = IML_SESSION_CLOSED;
      m_daily_realized_pnl = 0.0;
      ArrayFree(m_symbol_states);
      ArrayFree(m_active_signals);
      ArrayFree(m_active_positions);
      ResetDailyMetrics(AccountInfoDouble(ACCOUNT_EQUITY));
   }

   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Deinitialize and Flush State to Disk                             |
//+------------------------------------------------------------------+
void CIML_StateStore::Deinitialize()
{
   if(m_status == IML_STATUS_READY)
   {
      SaveState();
   }
   ArrayFree(m_symbol_states);
   ArrayFree(m_active_signals);
   ArrayFree(m_active_positions);
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Save State Struct to Binary File                                 |
//+------------------------------------------------------------------+
bool CIML_StateStore::SaveState()
{
   m_state.last_state_sync = TimeCurrent();
   
   int file_handle = FileOpen(m_state_file_path, FILE_WRITE|FILE_BIN|FILE_COMMON);
   if(file_handle == INVALID_HANDLE)
   {
      Print(IML_LOG_PREFIX, " STATE_STORE_ERR: Could not open state file for writing.");
      return false;
   }

   // 1. Write the main runtime state struct
   uint written = FileWriteStruct(file_handle, m_state);
   if(written <= 0)
   {
      Print(IML_LOG_PREFIX, " STATE_STORE_ERR: State structure write failed.");
      FileClose(file_handle);
      return false;
   }

   // 2. Write simple/scalar parameters
   FileWriteInteger(file_handle, m_session_state);
   FileWriteDouble(file_handle, m_daily_realized_pnl);

   // 3. Write Symbol States
   int sym_total = ArraySize(m_symbol_states);
   FileWriteInteger(file_handle, sym_total);
   for(int i = 0; i < sym_total; i++)
   {
      WriteSymbolState(file_handle, m_symbol_states[i]);
   }

   // 4. Write Active Signals
   int sig_total = ArraySize(m_active_signals);
   FileWriteInteger(file_handle, sig_total);
   for(int i = 0; i < sig_total; i++)
   {
      WriteSignalCandidate(file_handle, m_active_signals[i]);
   }

   // 5. Write Active Positions
   int pos_total = ArraySize(m_active_positions);
   FileWriteInteger(file_handle, pos_total);
   for(int i = 0; i < pos_total; i++)
   {
      WriteManagedPosition(file_handle, m_active_positions[i]);
   }

   FileClose(file_handle);
   return true;
}

//+------------------------------------------------------------------+
//| Load State Struct from Binary File                               |
//+------------------------------------------------------------------+
bool CIML_StateStore::LoadState()
{
   if(!FileIsExist(m_state_file_path, FILE_COMMON))
   {
      return false;
   }

   int file_handle = FileOpen(m_state_file_path, FILE_READ|FILE_BIN|FILE_COMMON);
   if(file_handle == INVALID_HANDLE)
   {
      return false;
   }

   // 1. Read the main runtime state struct
   uint read = FileReadStruct(file_handle, m_state);
   if(read <= 0)
   {
      Print(IML_LOG_PREFIX, " STATE_STORE_WARN: Corrupted state file found. Discarding.");
      FileClose(file_handle);
      return false;
   }

   // 2. Read simple/scalar parameters
   m_session_state = (ENUM_IML_SESSION_STATE)FileReadInteger(file_handle);
   m_daily_realized_pnl = FileReadDouble(file_handle);

   // 3. Read Symbol States
   int sym_total = FileReadInteger(file_handle);
   ArrayResize(m_symbol_states, sym_total);
   for(int i = 0; i < sym_total; i++)
   {
      ReadSymbolState(file_handle, m_symbol_states[i]);
   }

   // 4. Read Active Signals
   int sig_total = FileReadInteger(file_handle);
   ArrayResize(m_active_signals, sig_total);
   for(int i = 0; i < sig_total; i++)
   {
      ReadSignalCandidate(file_handle, m_active_signals[i]);
   }

   // 5. Read Active Positions
   int pos_total = FileReadInteger(file_handle);
   ArrayResize(m_active_positions, pos_total);
   for(int i = 0; i < pos_total; i++)
   {
      ReadManagedPosition(file_handle, m_active_positions[i]);
   }

   FileClose(file_handle);
   Print(IML_LOG_PREFIX, " STATE_STORE: Recovered state successfully. Last sync: ", TimeToString(m_state.last_state_sync));
   return true;
}

//+------------------------------------------------------------------+
//| Reset daily stats on session startup                            |
//+------------------------------------------------------------------+
void CIML_StateStore::ResetDailyMetrics(double starting_equity)
{
   m_state.last_state_sync   = TimeCurrent();
   m_state.starting_equity   = starting_equity;
   m_state.peak_equity       = starting_equity;
   m_state.current_drawdown  = 0.0;
   m_state.total_trades_today= 0;
   m_state.kill_switch_active= false;
   
   m_daily_realized_pnl      = 0.0;
   // We also clear daily ranges but keep symbol array
   int sym_total = ArraySize(m_symbol_states);
   for(int i = 0; i < sym_total; i++)
   {
      ZeroMemory(m_symbol_states[i].pmor);
   }
   SaveState();
}

//+------------------------------------------------------------------+
//| Update Dynamic drawdown metrics                                  |
//+------------------------------------------------------------------+
void CIML_StateStore::UpdateEquityDrawdown(double current_equity)
{
   CheckDayRollover();
   if(current_equity > m_state.peak_equity)
   {
      m_state.peak_equity = current_equity;
   }

   if(m_state.peak_equity > 0)
   {
      double dd = ((m_state.peak_equity - current_equity) / m_state.peak_equity) * 100.0;
      if(dd > m_state.current_drawdown)
      {
         m_state.current_drawdown = dd;
      }
   }
   SaveState();
}

//+------------------------------------------------------------------+
//| Increment Daily Trades Count                                     |
//+------------------------------------------------------------------+
void CIML_StateStore::IncrementTradeCount()
{
   CheckDayRollover();
   m_state.total_trades_today++;
   SaveState();
}

//+------------------------------------------------------------------+
//| Activate global Emergency Kill Switch                            |
//+------------------------------------------------------------------+
void CIML_StateStore::SetKillSwitch(bool active)
{
   m_state.kill_switch_active = active;
   SaveState();
}

//+------------------------------------------------------------------+
//| Day Rollover Check & Auto-Reset                                  |
//+------------------------------------------------------------------+
void CIML_StateStore::CheckDayRollover()
{
   datetime now = TimeCurrent();
   MqlDateTime dt_now, dt_last;
   TimeToStruct(now, dt_now);
   TimeToStruct(m_state.last_state_sync, dt_last);

   if(dt_now.day != dt_last.day || dt_now.mon != dt_last.mon || dt_now.year != dt_last.year)
   {
      // Rollover occurred!
      ResetDailyMetrics(AccountInfoDouble(ACCOUNT_EQUITY));
   }
}

//+------------------------------------------------------------------+
//| Internal helper to find/create symbol state                      |
//+------------------------------------------------------------------+
int CIML_StateStore::GetOrCreateSymbolStateIndex(string symbol)
{
   int total = ArraySize(m_symbol_states);
   for(int i = 0; i < total; i++)
   {
      if(m_symbol_states[i].symbol == symbol)
         return i;
   }

   ArrayResize(m_symbol_states, total + 1);
   m_symbol_states[total].symbol = symbol;
   ZeroMemory(m_symbol_states[total].pmor);
   m_symbol_states[total].last_trade_time = 0;
   return total;
}

//+------------------------------------------------------------------+
//| Core Get State with rollover checks                              |
//+------------------------------------------------------------------+
IML_RuntimeState CIML_StateStore::GetState()
{
   CheckDayRollover();
   return m_state;
}

//+------------------------------------------------------------------+
//| PMOR range per symbol getters & setters                          |
//+------------------------------------------------------------------+
bool CIML_StateStore::GetPMORRange(string symbol, PMORRange &range)
{
   CheckDayRollover();
   int idx = GetOrCreateSymbolStateIndex(symbol);
   range = m_symbol_states[idx].pmor;
   return true;
}

void CIML_StateStore::SetPMORRange(string symbol, const PMORRange &range)
{
   CheckDayRollover();
   int idx = GetOrCreateSymbolStateIndex(symbol);
   m_symbol_states[idx].pmor = range;
   SaveState();
}

//+------------------------------------------------------------------+
//| Last trade time per symbol getters & setters                     |
//+------------------------------------------------------------------+
datetime CIML_StateStore::GetLastTradeTime(string symbol)
{
   int idx = GetOrCreateSymbolStateIndex(symbol);
   return m_symbol_states[idx].last_trade_time;
}

void CIML_StateStore::SetLastTradeTime(string symbol, datetime time)
{
   int idx = GetOrCreateSymbolStateIndex(symbol);
   m_symbol_states[idx].last_trade_time = time;
   SaveState();
}

//+------------------------------------------------------------------+
//| Active Signal getters, adders, removers                          |
//+------------------------------------------------------------------+
bool CIML_StateStore::GetActiveSignal(int index, SignalCandidate &signal)
{
   if(index < 0 || index >= ArraySize(m_active_signals))
      return false;
   signal = m_active_signals[index];
   return true;
}

void CIML_StateStore::AddActiveSignal(const SignalCandidate &signal)
{
   int total = ArraySize(m_active_signals);
   ArrayResize(m_active_signals, total + 1);
   m_active_signals[total] = signal;
   SaveState();
}

void CIML_StateStore::RemoveActiveSignal(string traceId)
{
   int total = ArraySize(m_active_signals);
   int found_idx = -1;
   for(int i = 0; i < total; i++)
   {
      if(m_active_signals[i].traceId == traceId)
      {
         found_idx = i;
         break;
      }
   }
   if(found_idx != -1)
   {
      for(int i = found_idx; i < total - 1; i++)
      {
         m_active_signals[i] = m_active_signals[i + 1];
      }
      ArrayResize(m_active_signals, total - 1);
      SaveState();
   }
}

//+------------------------------------------------------------------+
//| Active Position getters, adders, updates, removers               |
//+------------------------------------------------------------------+
bool CIML_StateStore::GetActivePosition(int index, ManagedPosition &pos)
{
   if(index < 0 || index >= ArraySize(m_active_positions))
      return false;
   pos = m_active_positions[index];
   return true;
}

void CIML_StateStore::AddActivePosition(const ManagedPosition &pos)
{
   int total = ArraySize(m_active_positions);
   ArrayResize(m_active_positions, total + 1);
   m_active_positions[total] = pos;
   SaveState();
}

void CIML_StateStore::UpdateActivePosition(const ManagedPosition &pos)
{
   int total = ArraySize(m_active_positions);
   for(int i = 0; i < total; i++)
   {
      if(m_active_positions[i].ticket == pos.ticket)
      {
         m_active_positions[i] = pos;
         SaveState();
         break;
      }
   }
}

void CIML_StateStore::RemoveActivePosition(ulong ticket)
{
   int total = ArraySize(m_active_positions);
   int found_idx = -1;
   for(int i = 0; i < total; i++)
   {
      if(m_active_positions[i].ticket == ticket)
      {
         found_idx = i;
         break;
      }
   }
   if(found_idx != -1)
   {
      for(int i = found_idx; i < total - 1; i++)
      {
         m_active_positions[i] = m_active_positions[i + 1];
      }
      ArrayResize(m_active_positions, total - 1);
      SaveState();
   }
}

//+------------------------------------------------------------------+
//| Private Serialization Utility Helpers                            |
//+------------------------------------------------------------------+
void CIML_StateStore::WriteString(int handle, string str)
{
   int len = StringLen(str);
   FileWriteInteger(handle, len);
   if(len > 0)
   {
      FileWriteString(handle, str, len);
   }
}

string CIML_StateStore::ReadString(int handle)
{
   int len = FileReadInteger(handle);
   if(len > 0)
   {
      return FileReadString(handle, len);
   }
   return "";
}

void CIML_StateStore::WritePMORRange(int handle, const PMORRange &pmor)
{
   FileWriteLong(handle, pmor.london_start);
   FileWriteLong(handle, pmor.london_end);
   FileWriteDouble(handle, pmor.london_high);
   FileWriteDouble(handle, pmor.london_low);
   FileWriteInteger(handle, pmor.london_valid);

   FileWriteLong(handle, pmor.ny_start);
   FileWriteLong(handle, pmor.ny_end);
   FileWriteDouble(handle, pmor.ny_high);
   FileWriteDouble(handle, pmor.ny_low);
   FileWriteInteger(handle, pmor.ny_valid);
}

void CIML_StateStore::ReadPMORRange(int handle, PMORRange &pmor)
{
   pmor.london_start = (datetime)FileReadLong(handle);
   pmor.london_end = (datetime)FileReadLong(handle);
   pmor.london_high = FileReadDouble(handle);
   pmor.london_low = FileReadDouble(handle);
   pmor.london_valid = (bool)FileReadInteger(handle);

   pmor.ny_start = (datetime)FileReadLong(handle);
   pmor.ny_end = (datetime)FileReadLong(handle);
   pmor.ny_high = FileReadDouble(handle);
   pmor.ny_low = FileReadDouble(handle);
   pmor.ny_valid = (bool)FileReadInteger(handle);
}

void CIML_StateStore::WriteSymbolState(int handle, const SymbolState &state)
{
   WriteString(handle, state.symbol);
   WritePMORRange(handle, state.pmor);
   FileWriteLong(handle, state.last_trade_time);
}

void CIML_StateStore::ReadSymbolState(int handle, SymbolState &state)
{
   state.symbol = ReadString(handle);
   ReadPMORRange(handle, state.pmor);
   state.last_trade_time = (datetime)FileReadLong(handle);
}

void CIML_StateStore::WriteSignalCandidate(int handle, const SignalCandidate &sig)
{
   WriteString(handle, sig.symbol);
   FileWriteInteger(handle, sig.engineId);
   FileWriteInteger(handle, sig.strategyId);
   FileWriteInteger(handle, sig.direction);
   FileWriteDouble(handle, sig.entryPrice);
   FileWriteDouble(handle, sig.stopLoss);
   FileWriteDouble(handle, sig.takeProfit1);
   FileWriteDouble(handle, sig.takeProfit2);
   FileWriteDouble(handle, sig.confidence);
   FileWriteDouble(handle, sig.rawScore);
   FileWriteLong(handle, sig.timestamp);
   FileWriteLong(handle, sig.expiryTime);
   FileWriteInteger(handle, sig.sessionType);
   FileWriteInteger(handle, sig.regimeType);
   FileWriteDouble(handle, sig.vwapDistance);
   WriteString(handle, sig.reason);
   WriteString(handle, sig.traceId);
}

void CIML_StateStore::ReadSignalCandidate(int handle, SignalCandidate &sig)
{
   sig.symbol = ReadString(handle);
   sig.engineId = (EngineId)FileReadInteger(handle);
   sig.strategyId = (StrategyId)FileReadInteger(handle);
   sig.direction = (Direction)FileReadInteger(handle);
   sig.entryPrice = FileReadDouble(handle);
   sig.stopLoss = FileReadDouble(handle);
   sig.takeProfit1 = FileReadDouble(handle);
   sig.takeProfit2 = FileReadDouble(handle);
   sig.confidence = FileReadDouble(handle);
   sig.rawScore = FileReadDouble(handle);
   sig.timestamp = (datetime)FileReadLong(handle);
   sig.expiryTime = (datetime)FileReadLong(handle);
   sig.sessionType = (SessionType)FileReadInteger(handle);
   sig.regimeType = (RegimeType)FileReadInteger(handle);
   sig.vwapDistance = FileReadDouble(handle);
   sig.reason = ReadString(handle);
   sig.traceId = ReadString(handle);
}

void CIML_StateStore::WriteManagedPosition(int handle, const ManagedPosition &pos)
{
   FileWriteLong(handle, pos.ticket);
   FileWriteLong(handle, pos.magic);
   WriteString(handle, pos.symbol);
   FileWriteInteger(handle, pos.engineId);
   FileWriteInteger(handle, pos.strategyId);
   FileWriteInteger(handle, pos.direction);
   FileWriteDouble(handle, pos.volume);
   FileWriteDouble(handle, pos.entry_price);
   FileWriteDouble(handle, pos.current_price);
   FileWriteDouble(handle, pos.stop_loss);
   FileWriteDouble(handle, pos.take_profit);
   FileWriteDouble(handle, pos.profit);
   FileWriteLong(handle, pos.time_open);
   FileWriteInteger(handle, pos.status);
   WriteString(handle, pos.traceId);
}

void CIML_StateStore::ReadManagedPosition(int handle, ManagedPosition &pos)
{
   pos.ticket = (ulong)FileReadLong(handle);
   pos.magic = FileReadLong(handle);
   pos.symbol = ReadString(handle);
   pos.engineId = (EngineId)FileReadInteger(handle);
   pos.strategyId = (StrategyId)FileReadInteger(handle);
   pos.direction = (Direction)FileReadInteger(handle);
   pos.volume = FileReadDouble(handle);
   pos.entry_price = FileReadDouble(handle);
   pos.current_price = FileReadDouble(handle);
   pos.stop_loss = FileReadDouble(handle);
   pos.take_profit = FileReadDouble(handle);
   pos.profit = FileReadDouble(handle);
   pos.time_open = (datetime)FileReadLong(handle);
   pos.status = (TradeLifecycleStatus)FileReadInteger(handle);
   pos.traceId = ReadString(handle);
}

#endif // IML_STATE_STORE_MQH
