//+------------------------------------------------------------------+
//|                                        IML_MotherSupervisor.mqh  |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_MOTHERSUPERVISOR_MQH
#define IML_MOTHERSUPERVISOR_MQH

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
#include "IML_RuntimeVerifier.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_MotherSupervisor                                      |
//| Central decision authority. Evaluates candidates from Governors. |
//+------------------------------------------------------------------+
class CIML_MotherSupervisor
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   
   CIML_Config            m_config;
   CIML_BrokerSymbolMapper m_symbol_mapper;
   CIML_SessionEngine     m_session_engine;
   CIML_StateStore        m_state_store;
   CIML_RiskWarden        m_risk_warden;
   CIML_ExecutionManager  m_execution_manager;
   
   void Reject(SupervisorDecision &decision, string reason);
   
public:
   CIML_MotherSupervisor();
  ~CIML_MotherSupervisor();

   bool Initialize();
   void Deinitialize();

   bool BootupSequence(string symbol);
   void ShutdownSequence();
   bool IsSystemOperational();
   void HeartbeatDiagnostics();

   bool EvaluateCandidate(const SignalCandidate &candidate, 
                          const MiniGovernorVerdict &verdict,
                          CIML_VWAP_Module* vwap,
                          CIML_PMOR_Engine* pmor,
                          CIML_TMV_Engine* tmv,
                          CIML_AMD_Engine* amd,
                          CIML_SAE_Engine* sae,
                          SupervisorDecision &decision);

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
   
   CIML_Config*           GetConfig() { return &m_config; }
   CIML_BrokerSymbolMapper* GetSymbolMapper() { return &m_symbol_mapper; }
   CIML_SessionEngine*    GetSessionEngine() { return &m_session_engine; }
   CIML_StateStore*       GetStateStore() { return &m_state_store; }
   CIML_RiskWarden*       GetRiskWarden() { return &m_risk_warden; }
   CIML_ExecutionManager* GetExecutionManager() { return &m_execution_manager; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_MotherSupervisor::CIML_MotherSupervisor() : m_status(IML_STATUS_UNINITIALIZED)
{
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_MotherSupervisor::~CIML_MotherSupervisor()
{
   Deinitialize();
}

//+------------------------------------------------------------------+
//| Initialize                                                       |
//+------------------------------------------------------------------+
bool CIML_MotherSupervisor::Initialize()
{
   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Deinitialize                                                     |
//+------------------------------------------------------------------+
void CIML_MotherSupervisor::Deinitialize()
{
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| BootupSequence                                                   |
//+------------------------------------------------------------------+
bool CIML_MotherSupervisor::BootupSequence(string symbol)
{
   PrintFormat("[Supervisor] Starting BootupSequence for symbol: %s", symbol);
   
   // 1. Initialize configuration
   if(!m_config.Initialize())
   {
      Print("[Supervisor] [FATAL] Configuration initialization failed.");
      m_status = IML_STATUS_FAILED;
      return false;
   }
   
   // 2. Initialize symbol mapper and resolve allowed symbols (GER40, US100, etc)
   if(!m_symbol_mapper.Initialize() || !m_symbol_mapper.ResolveSymbols(m_config.AllowedSymbols()))
   {
      Print("[Supervisor] [FATAL] Symbol Mapper initialization or resolution failed.");
      m_status = IML_STATUS_FAILED;
      return false;
   }
   
   // 3. Initialize Session Engine
   if(!m_session_engine.Initialize(&m_config))
   {
      Print("[Supervisor] [FATAL] Session Engine initialization failed.");
      m_status = IML_STATUS_FAILED;
      return false;
   }
   
   // 4. Initialize State Store
   if(!m_state_store.Initialize(m_config.IsStateRecoveryEnabled()))
   {
      Print("[Supervisor] [FATAL] State Store initialization failed.");
      m_status = IML_STATUS_FAILED;
      return false;
   }
   
   // 5. Initialize Risk Warden and set parameter bounds from configuration
   if(!m_risk_warden.Initialize())
   {
      Print("[Supervisor] [FATAL] Risk Warden initialization failed.");
      m_status = IML_STATUS_FAILED;
      return false;
   }
   m_risk_warden.SetTradingEnabled(m_config.TradingEnabled());
   
   m_risk_warden.SetRiskParameters(
      m_config.MaxRiskPerTradePercent(), 
      1.0, 
      (double)m_config.MaxSpreadPointsGER40(), 
      m_config.MaxOpenPositions(), 
      m_config.MaxTradesPerSymbolPerDay(), 
      m_config.MaxDailyLossPercent()
   );
   
   // 6. Initialize Execution Manager
   if(!m_execution_manager.Initialize(m_config.GetMagicNumber()))
   {
      Print("[Supervisor] [FATAL] Execution Manager initialization failed.");
      m_status = IML_STATUS_FAILED;
      return false;
   }
   m_execution_manager.SetTradingEnabled(m_config.TradingEnabled());
   
   // 7. Instantiate and Run Runtime Verification Harness
   CIML_RuntimeVerifier verifier;
   bool overall_operational = false;
   
   if(!verifier.RunAllSelfTests(m_config, m_symbol_mapper, m_session_engine, m_state_store, m_risk_warden, m_execution_manager, overall_operational) || !overall_operational)
   {
      Print("[Supervisor] [FATAL] Runtime Verification and Self-Test suite reported FAILURE.");
      m_status = IML_STATUS_FAILED;
      return false;
   }
   
   m_status = IML_STATUS_READY;
   Print("[Supervisor] System is fully verified and OPERATIONAL.");
   return true;
}

//+------------------------------------------------------------------+
//| ShutdownSequence                                                 |
//+------------------------------------------------------------------+
void CIML_MotherSupervisor::ShutdownSequence()
{
   Print("[Supervisor] Shutting down system.");
   m_execution_manager.Deinitialize();
   m_risk_warden.Deinitialize();
   m_state_store.Deinitialize();
   m_session_engine.Deinitialize();
   m_symbol_mapper.Deinitialize();
   m_config.Deinitialize();
   Deinitialize();
}

//+------------------------------------------------------------------+
//| IsSystemOperational                                              |
//+------------------------------------------------------------------+
bool CIML_MotherSupervisor::IsSystemOperational()
{
   return (m_status == IML_STATUS_READY);
}

//+------------------------------------------------------------------+
//| HeartbeatDiagnostics                                             |
//+------------------------------------------------------------------+
void CIML_MotherSupervisor::HeartbeatDiagnostics()
{
   PrintFormat("[Supervisor] Heartbeat check. Status: %d", m_status);
}

//+------------------------------------------------------------------+
//| Reject helper                                                    |
//+------------------------------------------------------------------+
void CIML_MotherSupervisor::Reject(SupervisorDecision &decision, string reason)
{
   decision.approved = false;
   decision.finalTier = TIER_BLOCKED;
   decision.finalScore = 0;
   decision.riskMultiplier = 0.0;
   decision.rejectionReason = reason;
   decision.reason = "Candidate Rejected: " + reason;
   decision.decision_time = TimeCurrent();
}

//+------------------------------------------------------------------+
//| EvaluateCandidate                                                |
//+------------------------------------------------------------------+
bool CIML_MotherSupervisor::EvaluateCandidate(const SignalCandidate &candidate, 
                                              const MiniGovernorVerdict &verdict,
                                              CIML_VWAP_Module* vwap,
                                              CIML_PMOR_Engine* pmor,
                                              CIML_TMV_Engine* tmv,
                                              CIML_AMD_Engine* amd,
                                              CIML_SAE_Engine* sae,
                                              SupervisorDecision &decision)
{
   if(m_status != IML_STATUS_READY) return false;
   
   ZeroMemory(decision);
   decision.decision_time = TimeCurrent();
   decision.traceId = candidate.traceId;
   decision.dominantEngine = candidate.engineId;
   
   if(!verdict.passed || verdict.suggestedTier == TIER_BLOCKED)
   {
      Reject(decision, "Mini Governor blocked candidate: " + verdict.rejectionReason);
      return true;
   }
   
   double finalScore = verdict.adjustedConfidence;
   string supporting = "";
   string conflicting = "";
   string reason = candidate.reason + " | ";
   
   // We can evaluate other engines to see if they support or conflict.
   SignalCandidate temp_cand;
   
   // 1. Cross-engine check: PMOR Continuation
   if(candidate.strategyId == PMOR_CONTINUATION_BREAKOUT)
   {
      // - PMOR signal strengthened by VWAP confirmation.
      if(vwap != NULL && vwap->GetStatus() == IML_STATUS_READY)
      {
         VWAPSnapshot snap;
         if(vwap->GetSnapshot(snap))
         {
            if((candidate.direction == DIR_LONG && snap.is_above_vwap) || 
               (candidate.direction == DIR_SHORT && !snap.is_above_vwap))
            {
               finalScore += 10.0;
               supporting += "VWAP ";
            }
         }
      }
      
      // - PMOR Continuation strengthened by TMV trend continuation.
      if(tmv != NULL && tmv->GetStatus() == IML_STATUS_READY)
      {
         ENUM_IML_TRADE_DIRECTION tmv_dir = tmv->EvaluateSignal();
         if((candidate.direction == DIR_LONG && tmv_dir == IML_DIRECTION_BUY) ||
            (candidate.direction == DIR_SHORT && tmv_dir == IML_DIRECTION_SELL))
         {
            finalScore += 15.0;
            supporting += "TMV ";
         }
      }
      
      // - AMD sweep can block PMOR continuation if breakout looks manipulative.
      if(amd != NULL && amd->GetStatus() == IML_STATUS_READY)
      {
         if(amd->EvaluateAMD(temp_cand, vwap))
         {
            // If AMD signals a reversal opposite to our breakout
            if(temp_cand.direction != candidate.direction)
            {
               Reject(decision, "AMD sweep suggests manipulation, blocking PMOR breakout.");
               decision.conflictEngines = "AMD";
               return true;
            }
         }
      }
   }
   
   // 2. Cross-engine check: PMOR Exhaustion Reversal
   if(candidate.strategyId == PMOR_EXHAUSTION_REVERSAL)
   {
      // - PMOR Exhaustion Reversal strengthened by AMD manipulation confirmation.
      if(amd != NULL && amd->GetStatus() == IML_STATUS_READY)
      {
         if(amd->EvaluateAMD(temp_cand, vwap))
         {
            if(temp_cand.direction == candidate.direction)
            {
               finalScore += 20.0;
               supporting += "AMD ";
            }
         }
      }
      
      // - SAE anomaly can support PMOR Exhaustion Reversal if trend is not dominant.
      if(sae != NULL && sae->GetStatus() == IML_STATUS_READY)
      {
         if(sae->EvaluateSAE(temp_cand, vwap, tmv))
         {
            if(temp_cand.direction == candidate.direction)
            {
               finalScore += 15.0;
               supporting += "SAE ";
            }
         }
      }
      
      // - TMV can block SAE reversal if trend strength is overwhelming. (Applied generally to Reversals here too)
      if(tmv != NULL && tmv->GetStatus() == IML_STATUS_READY)
      {
         ENUM_IML_TRADE_DIRECTION tmv_dir = tmv->EvaluateSignal();
         if((candidate.direction == DIR_LONG && tmv_dir == IML_DIRECTION_SELL) ||
            (candidate.direction == DIR_SHORT && tmv_dir == IML_DIRECTION_BUY))
         {
            // Trend is strongly against our reversal
            Reject(decision, "Overwhelming trend (TMV) blocks Exhaustion Reversal.");
            decision.conflictEngines = "TMV";
            return true;
         }
      }
   }
   
   // 3. Cross-engine check: SAE Anomaly
   if(candidate.strategyId == SAE_STATISTICAL_ANOMALY_EDGE)
   {
      // - TMV can block SAE reversal if trend strength is overwhelming.
      if(tmv != NULL && tmv->GetStatus() == IML_STATUS_READY)
      {
         ENUM_IML_TRADE_DIRECTION tmv_dir = tmv->EvaluateSignal();
         if((candidate.direction == DIR_LONG && tmv_dir == IML_DIRECTION_SELL) ||
            (candidate.direction == DIR_SHORT && tmv_dir == IML_DIRECTION_BUY))
         {
            Reject(decision, "Overwhelming trend (TMV) blocks SAE Anomaly.");
            decision.conflictEngines = "TMV";
            return true;
         }
      }
   }

   // 4. Check VWAP structural alignment (VWAP can downgrade candidates that are chasing overextension)
   if(vwap != NULL && vwap->GetStatus() == IML_STATUS_READY)
   {
      VWAPSnapshot snap;
      if(vwap->GetSnapshot(snap))
      {
         if(candidate.strategyId == TMV_TREND_CONTINUATION || candidate.strategyId == PMOR_CONTINUATION_BREAKOUT)
         {
            if(candidate.direction == DIR_LONG && snap.distance_atr > 3.0)
            {
               finalScore -= 15.0; // Downgrade overextension
               conflicting += "VWAP_Ext ";
            }
            if(candidate.direction == DIR_SHORT && snap.distance_atr < -3.0)
            {
               finalScore -= 15.0;
               conflicting += "VWAP_Ext ";
            }
         }
      }
   }
   
   // 5. Session Relevance
   if(candidate.sessionType == SESSION_NONE)
   {
      // Optional: downgrade or reject if we enforce strictly. Here we downgrade.
      finalScore -= 10.0;
      conflicting += "Session_None ";
   }
   
   // 6. Market Regime
   if(candidate.regimeType == REGIME_RANDOM)
   {
      finalScore -= 10.0;
      conflicting += "Regime_Random ";
   }
   
   // 7. Check symbol-level exposure (Placeholder)
   // int openPositions = PositionsTotal();
   // if(openPositions > MAX_ALLOWED) ...
   
   // 8. Check recent trade history (Placeholder)
   // int lossesToday = GetRecentLosses();
   // if(lossesToday > MAX_LOSSES) ...
   
   // Set Final Tier based on score
   if(finalScore < 50.0) decision.finalTier = TIER_BLOCKED;
   else if(finalScore <= 64.0) decision.finalTier = TIER_WATCH_ONLY;
   else if(finalScore <= 74.0) decision.finalTier = TIER_MICRO;
   else if(finalScore <= 84.0) decision.finalTier = TIER_NORMAL;
   else decision.finalTier = TIER_PRIORITY;
   
   if(decision.finalTier == TIER_BLOCKED)
   {
      Reject(decision, "Score fell below executable threshold after cross-engine evaluation.");
      return true;
   }
   
   // Multipliers
   double multiplier = 0.0;
   if(decision.finalTier == TIER_MICRO) multiplier = 0.25;
   else if(decision.finalTier == TIER_NORMAL) multiplier = 1.0;
   else if(decision.finalTier == TIER_PRIORITY) multiplier = 2.0;
   
   decision.approved = (decision.finalTier != TIER_WATCH_ONLY && decision.finalTier != TIER_BLOCKED);
   decision.finalScore = finalScore;
   decision.riskMultiplier = multiplier;
   decision.supportingEngines = supporting;
   decision.conflictEngines = conflicting;
   decision.reason = reason + "Supports: [" + supporting + "] Conflicts: [" + conflicting + "]";
   
   return true;
}

#endif // IML_MOTHERSUPERVISOR_MQH
