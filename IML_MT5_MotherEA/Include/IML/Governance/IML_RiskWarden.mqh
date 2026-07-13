//+------------------------------------------------------------------+
//|                                              IML_RiskWarden.mqh  |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_RISKWARDEN_MQH
#define IML_RISKWARDEN_MQH

#include "../Core/IML_Constants.mqh"
#include "../Core/IML_Types.mqh"

//+------------------------------------------------------------------+
//| CLASS CIML_RiskWarden                                            |
//| Final hard gate before execution. Ensures all risk limits.       |
//+------------------------------------------------------------------+
class CIML_RiskWarden
{
private:
   ENUM_IML_MODULE_STATUS m_status;
   
   bool     m_trading_enabled;
   double   m_max_risk_percent_per_trade;
   double   m_min_reward_to_risk;
   double   m_max_spread_points;
   int      m_max_open_positions_total;
   int      m_max_open_positions_symbol;
   double   m_max_daily_loss_percent;
   int      m_max_trades_per_day;
   int      m_max_trades_per_symbol_day;
   
   double   m_daily_start_equity;
   int      m_trades_today_total;
   
   void     Reject(RiskDecision &decision, string reason);
   double   CalculateLotSize(string symbol, double entry_price, double stop_loss, double risk_money);
   double   NormalizeLotSize(string symbol, double lot_size);

public:
   CIML_RiskWarden();
  ~CIML_RiskWarden();

   bool     Initialize();
   void     Deinitialize();
   
   void     SetTradingEnabled(bool enabled) { m_trading_enabled = enabled; }
   void     SetRiskParameters(double risk_pct, double min_rr, double max_spread, int max_pos, int max_pos_sym, double max_daily_loss);

   bool     EvaluateRisk(const SignalCandidate &candidate, 
                         const SupervisorDecision &sup_decision, 
                         RiskDecision &decision);

   ENUM_IML_MODULE_STATUS GetStatus() const { return m_status; }
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CIML_RiskWarden::CIML_RiskWarden()
{
   m_status = IML_STATUS_UNINITIALIZED;
   m_trading_enabled = true;
   m_max_risk_percent_per_trade = 1.0;
   m_min_reward_to_risk = 1.0;
   m_max_spread_points = 20.0;
   m_max_open_positions_total = 5;
   m_max_open_positions_symbol = 2;
   m_max_daily_loss_percent = 5.0;
   m_max_trades_per_day = 10;
   m_max_trades_per_symbol_day = 3;
   m_daily_start_equity = 0.0;
   m_trades_today_total = 0;
}

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CIML_RiskWarden::~CIML_RiskWarden()
{
   Deinitialize();
}

//+------------------------------------------------------------------+
//| Initialize                                                       |
//+------------------------------------------------------------------+
bool CIML_RiskWarden::Initialize()
{
   m_status = IML_STATUS_READY;
   return true;
}

//+------------------------------------------------------------------+
//| Deinitialize                                                     |
//+------------------------------------------------------------------+
void CIML_RiskWarden::Deinitialize()
{
   m_status = IML_STATUS_UNINITIALIZED;
}

//+------------------------------------------------------------------+
//| Set parameters                                                   |
//+------------------------------------------------------------------+
void CIML_RiskWarden::SetRiskParameters(double risk_pct, double min_rr, double max_spread, int max_pos, int max_pos_sym, double max_daily_loss)
{
   m_max_risk_percent_per_trade = risk_pct;
   m_min_reward_to_risk = min_rr;
   m_max_spread_points = max_spread;
   m_max_open_positions_total = max_pos;
   m_max_open_positions_symbol = max_pos_sym;
   m_max_daily_loss_percent = max_daily_loss;
}

//+------------------------------------------------------------------+
//| Reject helper                                                    |
//+------------------------------------------------------------------+
void CIML_RiskWarden::Reject(RiskDecision &decision, string reason)
{
   decision.verdict = RISK_REJECTED;
   decision.rejectionReason = reason;
   decision.calculatedLots = 0.0;
   decision.actualRiskMoney = 0.0;
   decision.actualRiskPercent = 0.0;
   decision.marginRequired = 0.0;
}

//+------------------------------------------------------------------+
//| Normalize Lot Size                                               |
//+------------------------------------------------------------------+
double CIML_RiskWarden::NormalizeLotSize(string symbol, double lot_size)
{
   double min_vol = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
   double max_vol = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
   double step_vol = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);
   
   if(step_vol == 0) return 0.0;
   
   double steps = MathFloor(lot_size / step_vol);
   double norm_lot = steps * step_vol;
   
   if(norm_lot < min_vol) norm_lot = 0.0;
   if(norm_lot > max_vol) norm_lot = max_vol;
   
   return norm_lot;
}

//+------------------------------------------------------------------+
//| Calculate Lot Size                                               |
//+------------------------------------------------------------------+
double CIML_RiskWarden::CalculateLotSize(string symbol, double entry_price, double stop_loss, double risk_money)
{
   double tick_size = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
   double tick_value = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE);
   
   if(tick_size == 0 || tick_value == 0) return 0.0;
   
   double sl_distance = MathAbs(entry_price - stop_loss);
   if(sl_distance == 0) return 0.0;
   
   double ticks = sl_distance / tick_size;
   double risk_per_lot = ticks * tick_value;
   
   if(risk_per_lot == 0) return 0.0;
   
   double raw_lot = risk_money / risk_per_lot;
   return NormalizeLotSize(symbol, raw_lot);
}

//+------------------------------------------------------------------+
//| EvaluateRisk                                                     |
//+------------------------------------------------------------------+
bool CIML_RiskWarden::EvaluateRisk(const SignalCandidate &candidate, 
                                   const SupervisorDecision &sup_decision, 
                                   RiskDecision &decision)
{
   ZeroMemory(decision);
   decision.traceId = candidate.traceId;
   
   if(m_status != IML_STATUS_READY)
   {
      Reject(decision, "Risk Warden not ready");
      return true;
   }
   
   if(!sup_decision.approved)
   {
      Reject(decision, "Mother Supervisor did not approve");
      return true;
   }
   
   // 1. TradingEnabled must be true
   if(!m_trading_enabled || !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
   {
      Reject(decision, "Trading is disabled");
      return true;
   }
   
   // 2. Symbol must be allowed (Placeholder check)
   
   // 3. Symbol must be tradable
   if(SymbolInfoInteger(candidate.symbol, SYMBOL_TRADE_MODE) == SYMBOL_TRADE_MODE_DISABLED)
   {
      Reject(decision, "Symbol trade mode is disabled");
      return true;
   }
   
   // 4. Direction must be allowed
   // 5. Stop loss must exist
   if(candidate.stopLoss <= 0)
   {
      Reject(decision, "Missing stop loss");
      return true;
   }
   
   // 6. Stop loss must be on correct side of entry
   if(candidate.direction == DIR_LONG && candidate.stopLoss >= candidate.entryPrice)
   {
      Reject(decision, "Long SL >= Entry");
      return true;
   }
   if(candidate.direction == DIR_SHORT && candidate.stopLoss <= candidate.entryPrice)
   {
      Reject(decision, "Short SL <= Entry");
      return true;
   }
   
   // 7. Take profit must exist
   if(candidate.takeProfit1 <= 0 && candidate.takeProfit2 <= 0)
   {
      Reject(decision, "Missing take profit");
      return true;
   }
   
   // 8. Reward-to-risk must meet minimum
   double risk = MathAbs(candidate.entryPrice - candidate.stopLoss);
   double tp = candidate.takeProfit1 > 0 ? candidate.takeProfit1 : candidate.takeProfit2;
   double reward = MathAbs(tp - candidate.entryPrice);
   
   if(risk > 0)
   {
      decision.rewardToRisk = reward / risk;
      if(decision.rewardToRisk < m_min_reward_to_risk)
      {
         Reject(decision, "R:R below minimum: " + DoubleToString(decision.rewardToRisk, 2));
         return true;
      }
   }
   else
   {
      Reject(decision, "Risk distance is zero");
      return true;
   }
   
   // 11. Spread must be below configured threshold
   double point = SymbolInfoDouble(candidate.symbol, SYMBOL_POINT);
   double ask = SymbolInfoDouble(candidate.symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(candidate.symbol, SYMBOL_BID);
   double spread = (ask - bid) / point;
   
   if(spread > m_max_spread_points)
   {
      Reject(decision, "Spread exceeds maximum threshold");
      return true;
   }
   
   // 12. Daily loss must be below configured limit (Placeholder structure)
   double current_equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(m_daily_start_equity > 0)
   {
      double daily_loss_pct = ((m_daily_start_equity - current_equity) / m_daily_start_equity) * 100.0;
      if(daily_loss_pct > m_max_daily_loss_percent)
      {
         Reject(decision, "Daily loss limit reached");
         return true;
      }
   }
   
   // 13. Total open positions must be below limit
   int total_positions = PositionsTotal();
   if(total_positions >= m_max_open_positions_total)
   {
      Reject(decision, "Max total open positions reached");
      return true;
   }
   
   // 14. Same-symbol exposure must be within limit
   int symbol_positions = 0;
   for(int i = 0; i < total_positions; i++)
   {
      if(PositionGetSymbol(i) == candidate.symbol) symbol_positions++;
   }
   if(symbol_positions >= m_max_open_positions_symbol)
   {
      Reject(decision, "Max symbol open positions reached");
      return true;
   }
   
   // 15. Max trades per day must not be exceeded (Placeholder count)
   if(m_trades_today_total >= m_max_trades_per_day)
   {
      Reject(decision, "Max trades per day reached");
      return true;
   }
   
   // 16. Max trades per symbol per day must not be exceeded (Placeholder count)
   
   // 17. Stop distance must respect broker stops level
   long stops_level = SymbolInfoInteger(candidate.symbol, SYMBOL_TRADE_STOPS_LEVEL);
   if(risk / point < stops_level)
   {
      Reject(decision, "SL too close, violates stops level");
      return true;
   }
   
   // 18. Freeze level must be respected
   long freeze_level = SymbolInfoInteger(candidate.symbol, SYMBOL_TRADE_FREEZE_LEVEL);
   if(risk / point < freeze_level)
   {
      Reject(decision, "SL too close, violates freeze level");
      return true;
   }
   
   // 20. Candidate must not be expired
   if(candidate.expiryTime > 0 && TimeCurrent() > candidate.expiryTime)
   {
      Reject(decision, "Candidate expired");
      return true;
   }
   
   // Risk sizing calculation
   double risk_percent = m_max_risk_percent_per_trade;
   if(sup_decision.riskMultiplier > 0) risk_percent *= sup_decision.riskMultiplier;
   
   double allowed_risk_money = current_equity * (risk_percent / 100.0);
   
   // 9 & 10. Position size & lot size limits
   double lot_size = CalculateLotSize(candidate.symbol, candidate.entryPrice, candidate.stopLoss, allowed_risk_money);
   
   if(lot_size <= 0)
   {
      Reject(decision, "Calculated lot size is 0 (below broker minimum or SL too wide)");
      return true;
   }
   
   // Recalculate actual risk after normalization
   double tick_size = SymbolInfoDouble(candidate.symbol, SYMBOL_TRADE_TICK_SIZE);
   double tick_value = SymbolInfoDouble(candidate.symbol, SYMBOL_TRADE_TICK_VALUE);
   double ticks = risk / tick_size;
   double actual_risk_money = ticks * tick_value * lot_size;
   
   if(actual_risk_money > allowed_risk_money * 1.05) // Small tolerance for rounding
   {
      Reject(decision, "Actual risk exceeds allowed risk after lot normalization");
      return true;
   }
   
   // 19. Margin must be sufficient
   ENUM_ORDER_TYPE order_type = candidate.direction == DIR_LONG ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   double margin_required = 0;
   if(!OrderCalcMargin(order_type, candidate.symbol, lot_size, candidate.entryPrice, margin_required))
   {
      Reject(decision, "Failed to calculate margin");
      return true;
   }
   
   double free_margin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   if(margin_required > free_margin)
   {
      Reject(decision, "Insufficient free margin");
      return true;
   }
   
   // Approval
   decision.verdict = RISK_APPROVED;
   decision.calculatedLots = lot_size;
   decision.actualRiskMoney = actual_risk_money;
   decision.actualRiskPercent = (actual_risk_money / current_equity) * 100.0;
   decision.marginRequired = margin_required;
   decision.rejectionReason = "Approved";
   
   return true;
}

#endif // IML_RISKWARDEN_MQH
