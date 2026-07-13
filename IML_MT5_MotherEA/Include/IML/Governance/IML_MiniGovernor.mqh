//+------------------------------------------------------------------+
//|                                           IML_MiniGovernor.mqh   |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_MINIGOVERNOR_MQH
#define IML_MINIGOVERNOR_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"
#include "../Market/IML_VWAP_Module.mqh"

//+------------------------------------------------------------------+
//| Helper to map score to tier                                      |
//+------------------------------------------------------------------+
SupervisorTier MapScoreToTier(double score)
{
   if(score < 50.0) return TIER_BLOCKED;
   if(score <= 64.0) return TIER_WATCH_ONLY;
   if(score <= 74.0) return TIER_MICRO;
   if(score <= 84.0) return TIER_NORMAL;
   return TIER_PRIORITY;
}

//+------------------------------------------------------------------+
//| Helper to populate a rejected verdict                            |
//+------------------------------------------------------------------+
void RejectCandidate(MiniGovernorVerdict &verdict, EngineId engine, StrategyId strategy, string reason)
{
   verdict.passed = false;
   verdict.engineId = engine;
   verdict.strategyId = strategy;
   verdict.score = 0;
   verdict.suggestedTier = TIER_BLOCKED;
   verdict.rejectionReason = reason;
   verdict.adjustedConfidence = 0;
}

//+------------------------------------------------------------------+
//| Helper to check common validity criteria                         |
//+------------------------------------------------------------------+
bool CheckCommonCriteria(const SignalCandidate &candidate, MiniGovernorVerdict &verdict, CIML_VWAP_Module* vwap_module = NULL)
{
   if(candidate.symbol == "") 
   {
      RejectCandidate(verdict, candidate.engineId, candidate.strategyId, "Invalid symbol");
      return false;
   }
   if(candidate.direction == DIR_NONE) 
   {
      RejectCandidate(verdict, candidate.engineId, candidate.strategyId, "Invalid direction");
      return false;
   }
   if(candidate.entryPrice <= 0) 
   {
      RejectCandidate(verdict, candidate.engineId, candidate.strategyId, "Invalid entry price");
      return false;
   }
   if(candidate.stopLoss <= 0) 
   {
      RejectCandidate(verdict, candidate.engineId, candidate.strategyId, "Invalid stop loss");
      return false;
   }
   if(candidate.takeProfit1 <= 0 && candidate.takeProfit2 <= 0) 
   {
      RejectCandidate(verdict, candidate.engineId, candidate.strategyId, "Invalid take profit");
      return false;
   }
   if(candidate.confidence < 50.0) 
   {
      RejectCandidate(verdict, candidate.engineId, candidate.strategyId, "Confidence too low");
      return false;
   }
   if(candidate.reason == "") 
   {
      RejectCandidate(verdict, candidate.engineId, candidate.strategyId, "Missing reason text");
      return false;
   }
   
   // Check if candidate is fresh
   datetime now = TimeCurrent();
   if(candidate.timestamp > 0 && (now - candidate.timestamp) > 300) // 5 minutes max freshness
   {
      RejectCandidate(verdict, candidate.engineId, candidate.strategyId, "Candidate is stale");
      return false;
   }
   if(candidate.expiryTime > 0 && now > candidate.expiryTime)
   {
      RejectCandidate(verdict, candidate.engineId, candidate.strategyId, "Candidate is expired");
      return false;
   }
   
   // Session check (ensure it's not SESSION_NONE if that means closed)
   // Assuming SESSION_NONE is out of trading hours.
   // if(candidate.sessionType == SESSION_NONE)
   // {
   //    RejectCandidate(verdict, candidate.engineId, candidate.strategyId, "Invalid session");
   //    return false;
   // }
   
   return true;
}

//+------------------------------------------------------------------+
//| Evaluate PMOR Candidate                                          |
//+------------------------------------------------------------------+
void EvaluatePMORCandidate(SignalCandidate &candidate, MiniGovernorVerdict &verdict, CIML_VWAP_Module* vwap_module = NULL)
{
   if(!CheckCommonCriteria(candidate, verdict, vwap_module)) return;
   
   if(candidate.engineId != ENGINE_PMOR)
   {
      RejectCandidate(verdict, ENGINE_PMOR, candidate.strategyId, "Engine ID mismatch");
      return;
   }
   
   if(candidate.direction == DIR_LONG && candidate.stopLoss >= candidate.entryPrice)
   {
      RejectCandidate(verdict, ENGINE_PMOR, candidate.strategyId, "Long Stop Loss is not below entry");
      return;
   }
   if(candidate.direction == DIR_SHORT && candidate.stopLoss <= candidate.entryPrice)
   {
      RejectCandidate(verdict, ENGINE_PMOR, candidate.strategyId, "Short Stop Loss is not above entry");
      return;
   }

   if(vwap_module != NULL && vwap_module->GetStatus() == IML_STATUS_READY)
   {
      VWAPSnapshot snap;
      if(vwap_module->GetSnapshot(snap))
      {
         if(candidate.strategyId == PMOR_CONTINUATION_BREAKOUT)
         {
            if(candidate.direction == DIR_LONG && !snap.is_above_vwap && snap.slope < 0)
            {
               RejectCandidate(verdict, ENGINE_PMOR, candidate.strategyId, "Hostile VWAP for Long PMOR Breakout");
               return;
            }
            if(candidate.direction == DIR_SHORT && snap.is_above_vwap && snap.slope > 0)
            {
               RejectCandidate(verdict, ENGINE_PMOR, candidate.strategyId, "Hostile VWAP for Short PMOR Breakout");
               return;
            }
         }
      }
   }

   verdict.passed = true;
   verdict.engineId = candidate.engineId;
   verdict.strategyId = candidate.strategyId;
   verdict.score = candidate.confidence;
   verdict.adjustedConfidence = candidate.confidence;
   verdict.suggestedTier = MapScoreToTier(verdict.adjustedConfidence);
   verdict.rejectionReason = "";
}

//+------------------------------------------------------------------+
//| Evaluate TMV Candidate                                           |
//+------------------------------------------------------------------+
void EvaluateTMVCandidate(SignalCandidate &candidate, MiniGovernorVerdict &verdict, CIML_VWAP_Module* vwap_module = NULL)
{
   if(!CheckCommonCriteria(candidate, verdict, vwap_module)) return;
   
   if(candidate.engineId != ENGINE_TMV)
   {
      RejectCandidate(verdict, ENGINE_TMV, candidate.strategyId, "Engine ID mismatch");
      return;
   }

   if(candidate.direction == DIR_LONG && candidate.stopLoss >= candidate.entryPrice)
   {
      RejectCandidate(verdict, ENGINE_TMV, candidate.strategyId, "Long Stop Loss is not below entry");
      return;
   }
   if(candidate.direction == DIR_SHORT && candidate.stopLoss <= candidate.entryPrice)
   {
      RejectCandidate(verdict, ENGINE_TMV, candidate.strategyId, "Short Stop Loss is not above entry");
      return;
   }
   
   if(vwap_module != NULL && vwap_module->GetStatus() == IML_STATUS_READY)
   {
      VWAPSnapshot snap;
      if(vwap_module->GetSnapshot(snap))
      {
         if(candidate.direction == DIR_LONG && !snap.is_above_vwap)
         {
            RejectCandidate(verdict, ENGINE_TMV, candidate.strategyId, "Hostile VWAP: Long TMV under VWAP");
            return;
         }
         if(candidate.direction == DIR_SHORT && snap.is_above_vwap)
         {
            RejectCandidate(verdict, ENGINE_TMV, candidate.strategyId, "Hostile VWAP: Short TMV above VWAP");
            return;
         }
      }
   }
   
   verdict.passed = true;
   verdict.engineId = candidate.engineId;
   verdict.strategyId = candidate.strategyId;
   verdict.score = candidate.confidence;
   verdict.adjustedConfidence = candidate.confidence;
   verdict.suggestedTier = MapScoreToTier(verdict.adjustedConfidence);
   verdict.rejectionReason = "";
}

//+------------------------------------------------------------------+
//| Evaluate AMD Candidate                                           |
//+------------------------------------------------------------------+
void EvaluateAMDCandidate(SignalCandidate &candidate, MiniGovernorVerdict &verdict, CIML_VWAP_Module* vwap_module = NULL)
{
   if(!CheckCommonCriteria(candidate, verdict, vwap_module)) return;
   
   if(candidate.engineId != ENGINE_AMD)
   {
      RejectCandidate(verdict, ENGINE_AMD, candidate.strategyId, "Engine ID mismatch");
      return;
   }

   if(candidate.direction == DIR_LONG && candidate.stopLoss >= candidate.entryPrice)
   {
      RejectCandidate(verdict, ENGINE_AMD, candidate.strategyId, "Long Stop Loss is not below entry");
      return;
   }
   if(candidate.direction == DIR_SHORT && candidate.stopLoss <= candidate.entryPrice)
   {
      RejectCandidate(verdict, ENGINE_AMD, candidate.strategyId, "Short Stop Loss is not above entry");
      return;
   }
   
   verdict.passed = true;
   verdict.engineId = candidate.engineId;
   verdict.strategyId = candidate.strategyId;
   verdict.score = candidate.confidence;
   verdict.adjustedConfidence = candidate.confidence;
   verdict.suggestedTier = MapScoreToTier(verdict.adjustedConfidence);
   verdict.rejectionReason = "";
}

//+------------------------------------------------------------------+
//| Evaluate SAE Candidate                                           |
//+------------------------------------------------------------------+
void EvaluateSAECandidate(SignalCandidate &candidate, MiniGovernorVerdict &verdict, CIML_VWAP_Module* vwap_module = NULL)
{
   if(!CheckCommonCriteria(candidate, verdict, vwap_module)) return;
   
   if(candidate.engineId != ENGINE_SAE)
   {
      RejectCandidate(verdict, ENGINE_SAE, candidate.strategyId, "Engine ID mismatch");
      return;
   }

   if(candidate.direction == DIR_LONG && candidate.stopLoss >= candidate.entryPrice)
   {
      RejectCandidate(verdict, ENGINE_SAE, candidate.strategyId, "Long Stop Loss is not below entry");
      return;
   }
   if(candidate.direction == DIR_SHORT && candidate.stopLoss <= candidate.entryPrice)
   {
      RejectCandidate(verdict, ENGINE_SAE, candidate.strategyId, "Short Stop Loss is not above entry");
      return;
   }
   
   verdict.passed = true;
   verdict.engineId = candidate.engineId;
   verdict.strategyId = candidate.strategyId;
   verdict.score = candidate.confidence;
   verdict.adjustedConfidence = candidate.confidence;
   verdict.suggestedTier = MapScoreToTier(verdict.adjustedConfidence);
   verdict.rejectionReason = "";
}

#endif // IML_MINIGOVERNOR_MQH
