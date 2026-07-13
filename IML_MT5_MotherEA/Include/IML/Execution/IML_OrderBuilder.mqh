//+------------------------------------------------------------------+
//|                                             IML_OrderBuilder.mqh |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_ORDERBUILDER_MQH
#define IML_ORDERBUILDER_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_OrderBuilder                                          |
//| Prepares and validates MqlTradeRequest based on Candidate & Risk |
//+------------------------------------------------------------------+
class CIML_OrderBuilder
{
private:
   double NormalizePrice(string symbol, double price)
   {
      double tickSize = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
      if(tickSize == 0.0) return price;
      return MathRound(price / tickSize) * tickSize;
   }
   
   double NormalizeVolume(string symbol, double volume)
   {
      double step = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);
      double min = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
      double max = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
      if(step == 0.0) return volume;
      double normVol = MathRound(volume / step) * step;
      if(normVol < min) normVol = 0.0;
      if(normVol > max) normVol = max;
      return normVol;
   }

public:
   CIML_OrderBuilder() {}
   ~CIML_OrderBuilder() {}

   bool BuildRequest(const SignalCandidate &candidate, 
                     const RiskDecision &riskDecision, 
                     long magicNumber,
                     MqlTradeRequest &request)
   {
      ZeroMemory(request);
      
      request.action = TRADE_ACTION_DEAL;
      request.symbol = candidate.symbol;
      request.magic = magicNumber;
      
      request.volume = NormalizeVolume(candidate.symbol, riskDecision.calculatedLots);
      if(request.volume <= 0) return false;
      
      request.sl = NormalizePrice(candidate.symbol, candidate.stopLoss);
      
      double tp = candidate.takeProfit1 > 0 ? candidate.takeProfit1 : candidate.takeProfit2;
      if(tp > 0)
      {
         request.tp = NormalizePrice(candidate.symbol, tp);
      }
      
      if(candidate.direction == DIR_LONG)
      {
         request.type = ORDER_TYPE_BUY;
         request.price = NormalizePrice(candidate.symbol, SymbolInfoDouble(candidate.symbol, SYMBOL_ASK));
      }
      else if(candidate.direction == DIR_SHORT)
      {
         request.type = ORDER_TYPE_SELL;
         request.price = NormalizePrice(candidate.symbol, SymbolInfoDouble(candidate.symbol, SYMBOL_BID));
      }
      else
      {
         return false;
      }
      
      request.deviation = 10;
      
      // Get filling mode
      int filling = (int)SymbolInfoInteger(candidate.symbol, SYMBOL_FILLING_MODE);
      if((filling & SYMBOL_FILLING_FOK) != 0)
         request.type_filling = ORDER_FILLING_FOK;
      else if((filling & SYMBOL_FILLING_IOC) != 0)
         request.type_filling = ORDER_FILLING_IOC;
      else
         request.type_filling = ORDER_FILLING_RETURN;
      
      // Trace ID in order comment
      string traceIdStr = candidate.traceId;
      if(StringLen(traceIdStr) > 31) traceIdStr = StringSubstr(traceIdStr, 0, 31);
      request.comment = traceIdStr;
      
      return true;
   }
   
   bool ValidateRequest(const MqlTradeRequest &request, MqlTradeCheckResult &check_result)
   {
      return OrderCheck(request, check_result);
   }
};

#endif // IML_ORDERBUILDER_MQH
