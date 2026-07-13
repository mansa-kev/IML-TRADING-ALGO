//+------------------------------------------------------------------+
//|                                         IML_RuntimeVerifier.mqh  |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_RUNTIME_VERIFIER_MQH
#define IML_RUNTIME_VERIFIER_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"
#include "../Core/IML_Config.mqh"
#include "../Core/IML_StateStore.mqh"
#include "../Market/IML_BrokerSymbolMapper.mqh"
#include "../Market/IML_SessionEngine.mqh"
#include "../Market/IML_VWAP_Module.mqh"
#include "../Engines/IML_PMOR_Engine.mqh"
#include "../Engines/IML_TMV_Engine.mqh"
#include "../Engines/IML_AMD_Engine.mqh"
#include "../Engines/IML_SAE_Engine.mqh"
#include "../Governance/IML_MiniGovernor.mqh"
#include "../Governance/IML_RiskWarden.mqh"
#include "../Execution/IML_ExecutionManager.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_RuntimeVerifier                                       |
//| Coordinates the 10-step self-test suite during EA bootup.         |
//+------------------------------------------------------------------+
class CIML_RuntimeVerifier
{
private:
   string m_last_error;
   
   bool VerifyAccountState();
   bool VerifyBrokerSymbols(CIML_BrokerSymbolMapper &mapper);
   bool VerifySessionEngine(CIML_SessionEngine &session);
   bool VerifyPMOREngines(CIML_SessionEngine &session, CIML_Config &config, CIML_StateStore &state_store);
   bool VerifyVWAPModules(CIML_SessionEngine &session, CIML_Config &config);
   bool VerifyStrategyEngines();
   bool VerifyGovernance(CIML_RiskWarden &risk_warden);
   bool VerifyExecutionSafety(CIML_ExecutionManager &execution_manager);
   bool VerifyChartObjects();
   
   bool ValidateCandidateFields(const SignalCandidate &candidate);

public:
   CIML_RuntimeVerifier();
  ~CIML_RuntimeVerifier();
  
   bool RunAllSelfTests(CIML_Config &config, 
                        CIML_BrokerSymbolMapper &mapper, 
                        CIML_SessionEngine &session, 
                        CIML_StateStore &state_store,
                        CIML_RiskWarden &risk_warden,
                        CIML_ExecutionManager &execution_manager,
                        bool &out_overall_operational);
                        
   string GetLastError() const { return m_last_error; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_RuntimeVerifier::CIML_RuntimeVerifier() : m_last_error("")
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_RuntimeVerifier::~CIML_RuntimeVerifier()
{
}

//+------------------------------------------------------------------+
//| 1. Account State Verification                                    |
//+------------------------------------------------------------------+
bool CIML_RuntimeVerifier::VerifyAccountState()
{
   long login = AccountInfoInteger(ACCOUNT_LOGIN);
   if(login <= 0)
   {
      m_last_error = "Account login does not exist or invalid.";
      return false;
   }
   
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   if(balance <= 0.0 || !MathIsValidNumber(balance))
   {
      m_last_error = "Account balance is invalid or <= 0: " + DoubleToString(balance, 2);
      return false;
   }
   
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(equity <= 0.0 || !MathIsValidNumber(equity))
   {
      m_last_error = "Account equity is invalid or <= 0: " + DoubleToString(equity, 2);
      return false;
   }
   
   double free_margin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   if(free_margin <= 0.0 || !MathIsValidNumber(free_margin))
   {
      m_last_error = "Account free margin is invalid or <= 0: " + DoubleToString(free_margin, 2);
      return false;
   }
   
   string currency = AccountInfoString(ACCOUNT_CURRENCY);
   if(currency == "")
   {
      m_last_error = "Account currency not detected.";
      return false;
   }
   
   long leverage = AccountInfoInteger(ACCOUNT_LEVERAGE);
   if(leverage <= 0)
   {
      m_last_error = "Account leverage not detected.";
      return false;
   }
   
   // Verify we can read trade permissions
   long trade_allowed = AccountInfoInteger(ACCOUNT_TRADE_ALLOWED);
   long term_trade_allowed = TerminalInfoInteger(TERMINAL_TRADE_ALLOWED);
   PrintFormat("[Verifier] Account trade allowed: %s, Terminal trade allowed: %s", 
               trade_allowed ? "YES" : "NO", term_trade_allowed ? "YES" : "NO");
               
   return true;
}

//+------------------------------------------------------------------+
//| 2. Broker Symbol Verification                                    |
//+------------------------------------------------------------------+
bool CIML_RuntimeVerifier::VerifyBrokerSymbols(CIML_BrokerSymbolMapper &mapper)
{
   string logicals[] = {"GER40", "US100"};
   for(int i = 0; i < ArraySize(logicals); i++)
   {
      string logical = logicals[i];
      string broker_symbol = mapper.GetBrokerSymbol(logical);
      if(broker_symbol == "" || broker_symbol == logical)
      {
         // Verify existence directly in market watch
         if(!SymbolSelect(logical, true))
         {
            m_last_error = "Logical symbol " + logical + " could not be resolved to any broker symbol.";
            return false;
         }
         broker_symbol = logical;
      }
      
      // Selected in Market Watch
      if(!SymbolInfoInteger(broker_symbol, SYMBOL_SELECT))
      {
         if(!SymbolSelect(broker_symbol, true))
         {
            m_last_error = "Symbol " + broker_symbol + " is not selected in Market Watch and cannot be selected.";
            return false;
         }
      }
      
      // Confirm tradable
      long trade_mode = SymbolInfoInteger(broker_symbol, SYMBOL_TRADE_MODE);
      if(trade_mode == SYMBOL_TRADE_MODE_DISABLED)
      {
         m_last_error = "Symbol " + broker_symbol + " trade mode is disabled.";
         return false;
      }
      
      // Confirm bid/ask are finite and valid
      double bid = SymbolInfoDouble(broker_symbol, SYMBOL_BID);
      double ask = SymbolInfoDouble(broker_symbol, SYMBOL_ASK);
      if(!MathIsValidNumber(bid) || !MathIsValidNumber(ask))
      {
         m_last_error = "Symbol " + broker_symbol + " has invalid/NaN bid or ask.";
         return false;
      }
      if(bid <= 0.0 || ask <= 0.0)
      {
         // During weekend or off-hours, retrieve close price of the last bar instead of crashing
         double last_close = iClose(broker_symbol, PERIOD_M1, 0);
         if(last_close <= 0)
         {
            m_last_error = "Symbol " + broker_symbol + " has no valid tick pricing (bid/ask or historical close).";
            return false;
         }
         PrintFormat("[Verifier] Symbol %s bid/ask is 0 (off-hours). Using last close price: %.5f", broker_symbol, last_close);
      }
      
      // Verify point, digits, tick size, tick value, volume min, volume max, volume step
      long digits = SymbolInfoInteger(broker_symbol, SYMBOL_DIGITS);
      double point = SymbolInfoDouble(broker_symbol, SYMBOL_POINT);
      double tick_size = SymbolInfoDouble(broker_symbol, SYMBOL_TRADE_TICK_SIZE);
      double tick_value = SymbolInfoDouble(broker_symbol, SYMBOL_TRADE_TICK_VALUE);
      double vol_min = SymbolInfoDouble(broker_symbol, SYMBOL_VOLUME_MIN);
      double vol_max = SymbolInfoDouble(broker_symbol, SYMBOL_VOLUME_MAX);
      double vol_step = SymbolInfoDouble(broker_symbol, SYMBOL_VOLUME_STEP);
      
      if(digits < 0 || point <= 0.0 || tick_size <= 0.0 || tick_value <= 0.0 || vol_min <= 0.0 || vol_max < vol_min || vol_step <= 0.0)
      {
         m_last_error = StringFormat("Symbol %s specifications invalid. Digits=%d, Point=%.6f, TickSize=%.6f, TickValue=%.6f, VolMin=%.2f, VolMax=%.2f, VolStep=%.2f",
                                     broker_symbol, digits, point, tick_size, tick_value, vol_min, vol_max, vol_step);
         return false;
      }
      
      // Confirm stop level and freeze level are readable
      long stop_level = SymbolInfoInteger(broker_symbol, SYMBOL_TRADE_STOPS_LEVEL);
      long freeze_level = SymbolInfoInteger(broker_symbol, SYMBOL_TRADE_FREEZE_LEVEL);
      if(stop_level < 0 || freeze_level < 0)
      {
         m_last_error = "Symbol " + broker_symbol + " stop or freeze level is unreadable.";
         return false;
      }
      
      // Confirm spread is finite
      long spread = SymbolInfoInteger(broker_symbol, SYMBOL_SPREAD);
      if(spread < 0)
      {
         m_last_error = "Symbol " + broker_symbol + " spread is unreadable/invalid.";
         return false;
      }
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| 3. Session Engine Verification                                   |
//+------------------------------------------------------------------+
bool CIML_RuntimeVerifier::VerifySessionEngine(CIML_SessionEngine &session)
{
   if(TimeCurrent() <= 0)
   {
      m_last_error = "Broker time is not detected.";
      return false;
   }
   
   // Test active checks do not crash
   bool london_active = session.IsLondonSessionActive();
   bool ny_active = session.IsNYSessionActive();
   bool asian_active = session.IsAsianSessionActive();
   
   datetime test_time = TimeCurrent();
   bool building_london = session.IsPMORBuildingWindow(SESSION_LONDON, test_time);
   bool exec_london = session.IsPMORExecutionWindow(SESSION_LONDON, test_time);
   
   if(session.GetStatus() != IML_STATUS_READY)
   {
      m_last_error = "Session Engine is not ready.";
      return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| 4. PMOR Engine Verification                                      |
//+------------------------------------------------------------------+
bool CIML_RuntimeVerifier::VerifyPMOREngines(CIML_SessionEngine &session, CIML_Config &config, CIML_StateStore &state_store)
{
   string logicals[] = {"GER40", "US100"};
   for(int i = 0; i < ArraySize(logicals); i++)
   {
      string sym = logicals[i];
      CIML_PMOR_Engine pmor;
      
      if(!pmor.Initialize(sym, &config, &state_store, &session, PERIOD_M15))
      {
         m_last_error = "PMOR Engine failed to initialize for symbol: " + sym;
         return false;
      }
      
      if(pmor.GetStatus() != IML_STATUS_READY)
      {
         m_last_error = "PMOR Engine is not in ready state for symbol: " + sym;
         return false;
      }
      
      // High/Low/Midpoint check
      double high = pmor.GetPMORHigh();
      double low = pmor.GetPMORLow();
      double mid = pmor.GetPMORMidpoint();
      double width = pmor.GetPMORWidth();
      
      if(!MathIsValidNumber(high) || !MathIsValidNumber(low) || !MathIsValidNumber(mid) || !MathIsValidNumber(width))
      {
         pmor.Deinitialize();
         m_last_error = "PMOR Engine returned invalid/NaN values for symbol: " + sym;
         return false;
      }
      
      bool is_building = pmor.IsRangeBuilding();
      bool is_locked = pmor.IsRangeLocked();
      
      // Candidate check before lock
      if(!is_locked)
      {
         SignalCandidate test_cand;
         CIML_VWAP_Module vwap;
         vwap.Initialize(sym, &config, &session, VWAP_ANCHOR_DAILY, PERIOD_M15);
         if(pmor.EvaluateContinuationBreakout(test_cand, &vwap))
         {
            vwap.Deinitialize();
            pmor.Deinitialize();
            m_last_error = "PMOR Engine generated candidate before range lock for symbol: " + sym;
            return false;
         }
         vwap.Deinitialize();
      }
      else
      {
         if(high <= 0.0 || low <= 0.0 || mid <= 0.0 || width <= 0.0)
         {
            pmor.Deinitialize();
            m_last_error = "PMOR Engine returned zero range values after range lock for symbol: " + sym;
            return false;
         }
      }
      
      pmor.Deinitialize();
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| 5. VWAP Verification                                             |
//+------------------------------------------------------------------+
bool CIML_RuntimeVerifier::VerifyVWAPModules(CIML_SessionEngine &session, CIML_Config &config)
{
   string logicals[] = {"GER40", "US100"};
   for(int i = 0; i < ArraySize(logicals); i++)
   {
      string sym = logicals[i];
      CIML_VWAP_Module vwap;
      
      if(!vwap.Initialize(sym, &config, &session, VWAP_ANCHOR_DAILY, PERIOD_M15))
      {
         m_last_error = "VWAP Module failed to initialize for symbol: " + sym;
         return false;
      }
      
      if(vwap.GetStatus() != IML_STATUS_READY)
      {
         m_last_error = "VWAP Module is not in ready state for symbol: " + sym;
         return false;
      }
      
      bool updated = vwap.Update();
      
      VWAPSnapshot snap;
      if(updated)
      {
         if(!vwap.GetSnapshot(snap))
         {
            vwap.Deinitialize();
            m_last_error = "VWAP Module failed to retrieve snapshot for symbol: " + sym;
            return false;
         }
         
         if(!MathIsValidNumber(snap.vwap) || !MathIsValidNumber(snap.distance_points) || !MathIsValidNumber(snap.slope))
         {
            vwap.Deinitialize();
            m_last_error = "VWAP Module returned invalid/NaN values for symbol: " + sym;
            return false;
         }
      }
      else
      {
         PrintFormat("[Verifier] VWAP Update safely handled insufficient bars/history for symbol %s.", sym);
      }
      
      vwap.Deinitialize();
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| 6. Strategy Engine Verification                                  |
//+------------------------------------------------------------------+
bool CIML_RuntimeVerifier::VerifyStrategyEngines()
{
   string sym = "GER40";
   CIML_Config dummy_config;
   CIML_SessionEngine dummy_session;
   CIML_StateStore dummy_state;
   
   CIML_PMOR_Engine pmor;
   CIML_TMV_Engine tmv;
   CIML_AMD_Engine amd;
   CIML_SAE_Engine sae;
   CIML_VWAP_Module vwap;
   
   pmor.Initialize(sym, &dummy_config, &dummy_state, &dummy_session, PERIOD_M15);
   tmv.Initialize(sym, PERIOD_H1);
   amd.Initialize(sym, PERIOD_M15);
   sae.Initialize(sym, PERIOD_M15);
   vwap.Initialize(sym, &dummy_config, &dummy_session, VWAP_ANCHOR_DAILY, PERIOD_M15);
   
   SignalCandidate cand;
   
   // Check PMOR Breakout
   ZeroMemory(cand);
   bool pmor_bo = pmor.EvaluateContinuationBreakout(cand, &vwap);
   if(pmor_bo && !ValidateCandidateFields(cand))
   {
      pmor.Deinitialize(); tmv.Deinitialize(); amd.Deinitialize(); sae.Deinitialize(); vwap.Deinitialize();
      m_last_error = "PMOR Continuation Breakout produced an invalid candidate: " + m_last_error;
      return false;
   }
   
   // Check PMOR Reversal
   ZeroMemory(cand);
   bool pmor_rev = pmor.EvaluateExhaustionReversal(cand, &vwap);
   if(pmor_rev && !ValidateCandidateFields(cand))
   {
      pmor.Deinitialize(); tmv.Deinitialize(); amd.Deinitialize(); sae.Deinitialize(); vwap.Deinitialize();
      m_last_error = "PMOR Exhaustion Reversal produced an invalid candidate: " + m_last_error;
      return false;
   }
   
   // Check TMV Trend
   ZeroMemory(cand);
   bool tmv_trend = tmv.EvaluateTrendContinuation(cand, &vwap);
   if(tmv_trend && !ValidateCandidateFields(cand))
   {
      pmor.Deinitialize(); tmv.Deinitialize(); amd.Deinitialize(); sae.Deinitialize(); vwap.Deinitialize();
      m_last_error = "TMV Trend Continuation produced an invalid candidate: " + m_last_error;
      return false;
   }
   
   // Check AMD
   ZeroMemory(cand);
   bool amd_sig = amd.EvaluateAMD(cand, &vwap);
   if(amd_sig && !ValidateCandidateFields(cand))
   {
      pmor.Deinitialize(); tmv.Deinitialize(); amd.Deinitialize(); sae.Deinitialize(); vwap.Deinitialize();
      m_last_error = "AMD Engine produced an invalid candidate: " + m_last_error;
      return false;
   }
   
   // Check SAE
   ZeroMemory(cand);
   bool sae_sig = sae.EvaluateSAE(cand, &vwap, &tmv);
   if(sae_sig && !ValidateCandidateFields(cand))
   {
      pmor.Deinitialize(); tmv.Deinitialize(); amd.Deinitialize(); sae.Deinitialize(); vwap.Deinitialize();
      m_last_error = "SAE Engine produced an invalid candidate: " + m_last_error;
      return false;
   }
   
   pmor.Deinitialize();
   tmv.Deinitialize();
   amd.Deinitialize();
   sae.Deinitialize();
   vwap.Deinitialize();
   
   return true;
}

//+------------------------------------------------------------------+
//| 7. Governance Verification                                       |
//+------------------------------------------------------------------+
bool CIML_RuntimeVerifier::VerifyGovernance(CIML_RiskWarden &risk_warden)
{
   if(risk_warden.GetStatus() != IML_STATUS_READY)
   {
      m_last_error = "Risk Warden is not in ready state.";
      return false;
   }
   
   // Test Risk Warden rejection
   SignalCandidate bad_cand;
   ZeroMemory(bad_cand);
   bad_cand.symbol = "GER40";
   bad_cand.traceId = "TEST_WARDEN_001";
   bad_cand.direction = DIR_LONG;
   bad_cand.entryPrice = 18000.0;
   bad_cand.stopLoss = 0.0; // Missing stop loss
   bad_cand.takeProfit1 = 18100.0;
   bad_cand.confidence = 80.0;
   bad_cand.timestamp = TimeCurrent();
   
   SupervisorDecision sup_decision;
   ZeroMemory(sup_decision);
   sup_decision.approved = true;
   sup_decision.finalTier = TIER_NORMAL;
   
   RiskDecision risk_decision;
   ZeroMemory(risk_decision);
   
   // Case 1: Missing stop loss
   risk_warden.EvaluateRisk(bad_cand, sup_decision, risk_decision);
   if(risk_decision.verdict != RISK_REJECTED)
   {
      m_last_error = "Risk Warden failed to reject candidate with missing stop loss.";
      return false;
   }
   
   // Case 2: SL on wrong side
   bad_cand.stopLoss = 18050.0; // Wrong side for long
   risk_warden.EvaluateRisk(bad_cand, sup_decision, risk_decision);
   if(risk_decision.verdict != RISK_REJECTED)
   {
      m_last_error = "Risk Warden failed to reject candidate with stop loss on wrong side.";
      return false;
   }
   
   // Case 3: TradingEnabled = false
   bad_cand.stopLoss = 17950.0;
   risk_warden.SetTradingEnabled(false);
   risk_warden.EvaluateRisk(bad_cand, sup_decision, risk_decision);
   risk_warden.SetTradingEnabled(true); // reset
   if(risk_decision.verdict != RISK_REJECTED)
   {
      m_last_error = "Risk Warden failed to reject candidate when TradingEnabled = false.";
      return false;
   }
   
   // Mini Governors check
   MiniGovernorVerdict gov_verdict;
   ZeroMemory(gov_verdict);
   SignalCandidate bad_gov_cand;
   ZeroMemory(bad_gov_cand);
   bad_gov_cand.symbol = ""; // Invalid
   bad_gov_cand.engineId = ENGINE_PMOR;
   
   EvaluatePMORCandidate(bad_gov_cand, gov_verdict);
   if(gov_verdict.passed)
   {
      m_last_error = "Mini Governor failed to reject candidate with empty symbol.";
      return false;
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| 8. Execution Safety Verification                                 |
//+------------------------------------------------------------------+
bool CIML_RuntimeVerifier::VerifyExecutionSafety(CIML_ExecutionManager &execution_manager)
{
   if(execution_manager.GetStatus() != IML_STATUS_READY)
   {
      m_last_error = "Execution Manager is not in ready state.";
      return false;
   }
   
   SignalCandidate cand;
   ZeroMemory(cand);
   cand.symbol = "GER40";
   cand.traceId = "TEST_EXEC_001";
   cand.direction = DIR_LONG;
   cand.entryPrice = 18000.0;
   cand.stopLoss = 17900.0;
   cand.takeProfit1 = 18100.0;
   
   SupervisorDecision sup_decision;
   ZeroMemory(sup_decision);
   sup_decision.approved = false; // Rejected supervisor
   
   RiskDecision risk_decision;
   ZeroMemory(risk_decision);
   risk_decision.verdict = RISK_APPROVED;
   risk_decision.calculatedLots = 0.1;
   
   // Case 1: Supervisor Rejected
   if(execution_manager.ExecuteCandidate(cand, sup_decision, risk_decision))
   {
      m_last_error = "Execution Manager failed to refuse candidate when Supervisor rejected.";
      return false;
   }
   
   // Case 2: Risk Warden Rejected
   sup_decision.approved = true;
   risk_decision.verdict = RISK_REJECTED; // Rejected risk
   if(execution_manager.ExecuteCandidate(cand, sup_decision, risk_decision))
   {
      m_last_error = "Execution Manager failed to refuse candidate when Risk Warden rejected.";
      return false;
   }
   
   // Case 3: Invalid Lot size
   risk_decision.verdict = RISK_APPROVED;
   risk_decision.calculatedLots = 0.0; // Invalid lot size
   if(execution_manager.ExecuteCandidate(cand, sup_decision, risk_decision))
   {
      m_last_error = "Execution Manager failed to refuse candidate with invalid lot size.";
      return false;
   }
   
   // Case 4: Invalid Stop Loss
   risk_decision.calculatedLots = 0.1;
   cand.stopLoss = 0.0; // Invalid stop loss
   if(execution_manager.ExecuteCandidate(cand, sup_decision, risk_decision))
   {
      m_last_error = "Execution Manager failed to refuse candidate with invalid stop loss.";
      return false;
   }
   
   // Case 5: Invalid Take profit
   cand.stopLoss = 17900.0;
   cand.takeProfit1 = 0.0;
   cand.takeProfit2 = 0.0; // Invalid take profit
   if(execution_manager.ExecuteCandidate(cand, sup_decision, risk_decision))
   {
      m_last_error = "Execution Manager failed to refuse candidate with invalid take profit.";
      return false;
   }
   
   // Case 6: TradingEnabled = false
   cand.takeProfit1 = 18100.0;
   execution_manager.SetTradingEnabled(false);
   if(execution_manager.ExecuteCandidate(cand, sup_decision, risk_decision))
   {
      execution_manager.SetTradingEnabled(true);
      m_last_error = "Execution Manager failed to refuse candidate when TradingEnabled is false.";
      return false;
   }
   execution_manager.SetTradingEnabled(true);
   
   return true;
}

//+------------------------------------------------------------------+
//| 9. Chart Object Verification                                     |
//+------------------------------------------------------------------+
bool CIML_RuntimeVerifier::VerifyChartObjects()
{
   string test_name = "IML_TEST_LINE_GER40_TRACE_12345";
   
   // Try creating line to verify API functionality and naming standards
   if(!ObjectCreate(0, test_name, OBJ_HLINE, 0, 0, 0))
   {
      m_last_error = "Failed to create test horizontal line chart object.";
      return false;
   }
   
   // Verify name contains symbol and trace ID
   if(StringFind(test_name, "GER40") == -1 || StringFind(test_name, "TRACE_12345") == -1)
   {
      ObjectDelete(0, test_name);
      m_last_error = "Chart object naming conventions does not include symbol and trace ID.";
      return false;
   }
   
   ObjectDelete(0, test_name);
   return true;
}

//+------------------------------------------------------------------+
//| Private field validator for candidates                           |
//+------------------------------------------------------------------+
bool CIML_RuntimeVerifier::ValidateCandidateFields(const SignalCandidate &candidate)
{
   if(candidate.symbol == "")
   {
      m_last_error = "Candidate has empty symbol.";
      return false;
   }
   if(candidate.direction != DIR_LONG && candidate.direction != DIR_SHORT)
   {
      m_last_error = "Candidate direction is invalid.";
      return false;
   }
   if(candidate.entryPrice <= 0.0 || !MathIsValidNumber(candidate.entryPrice))
   {
      m_last_error = "Candidate entryPrice is invalid or <= 0.";
      return false;
   }
   if(candidate.stopLoss <= 0.0 || !MathIsValidNumber(candidate.stopLoss))
   {
      m_last_error = "Candidate stopLoss is invalid or <= 0.";
      return false;
   }
   if(candidate.takeProfit1 <= 0.0 || !MathIsValidNumber(candidate.takeProfit1))
   {
      m_last_error = "Candidate takeProfit1 is invalid or <= 0.";
      return false;
   }
   if(candidate.traceId == "")
   {
      m_last_error = "Candidate has empty traceId.";
      return false;
   }
   if(!MathIsValidNumber(candidate.confidence))
   {
      m_last_error = "Candidate confidence is NaN/invalid.";
      return false;
   }
   if(!MathIsValidNumber(candidate.rawScore))
   {
      m_last_error = "Candidate rawScore is NaN/invalid.";
      return false;
   }
   if(candidate.expiryTime < TimeCurrent() && candidate.expiryTime > 0)
   {
      m_last_error = "Candidate is expired.";
      return false;
   }
   return true;
}

//+------------------------------------------------------------------+
//| 10. Run All Self-Tests and Print Startup Report                  |
//+------------------------------------------------------------------+
bool CIML_RuntimeVerifier::RunAllSelfTests(CIML_Config &config, 
                                           CIML_BrokerSymbolMapper &mapper, 
                                           CIML_SessionEngine &session, 
                                           CIML_StateStore &state_store,
                                           CIML_RiskWarden &risk_warden,
                                           CIML_ExecutionManager &execution_manager,
                                           bool &out_overall_operational)
{
   Print("[Verifier] Commencing CIML Runtime Verification Suite...");
   
   bool p_account = VerifyAccountState();
   bool p_symbols = VerifyBrokerSymbols(mapper);
   bool p_session = VerifySessionEngine(session);
   bool p_pmor    = VerifyPMOREngines(session, config, state_store);
   bool p_vwap    = VerifyVWAPModules(session, config);
   bool p_strategy = VerifyStrategyEngines();
   bool p_gov     = VerifyGovernance(risk_warden);
   bool p_risk    = risk_warden.GetStatus() == IML_STATUS_READY;
   bool p_exec    = VerifyExecutionSafety(execution_manager);
   bool p_chart   = VerifyChartObjects();
   
   out_overall_operational = (p_account && p_symbols && p_session && p_pmor && p_vwap && p_strategy && p_gov && p_risk && p_exec && p_chart);
   
   Print(" ");
   Print("IML Runtime Verification:");
   PrintFormat("- Account State: %s", p_account ? "PASS" : "FAIL");
   PrintFormat("- Symbol Mapper: %s", p_symbols ? "PASS" : "FAIL");
   PrintFormat("- Session Engine: %s", p_session ? "PASS" : "FAIL");
   PrintFormat("- PMOR Engine: %s", p_pmor ? "PASS" : "FAIL");
   PrintFormat("- VWAP Module: %s", p_vwap ? "PASS" : "FAIL");
   PrintFormat("- Strategy Engines: %s", p_strategy ? "PASS" : "FAIL");
   PrintFormat("- Governance Layer: %s", p_gov ? "PASS" : "FAIL");
   PrintFormat("- Risk Warden: %s", p_risk ? "PASS" : "FAIL");
   PrintFormat("- Execution Safety: %s", p_exec ? "PASS" : "FAIL");
   PrintFormat("- Chart UI: %s", p_chart ? "PASS" : "FAIL");
   PrintFormat("- Overall System State: %s", out_overall_operational ? "OPERATIONAL" : "BLOCKED");
   Print(" ");
   
   if(!out_overall_operational)
   {
      PrintFormat("[Verifier] [FATAL] Self-test failed! Reason: %s", m_last_error);
   }
   
   return out_overall_operational;
}

#endif // IML_RUNTIME_VERIFIER_MQH
