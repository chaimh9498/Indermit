CREATE TRIGGER IF NOT EXISTS apply_signup_credit_grant
AFTER INSERT ON signup_credit_grants
WHEN NOT EXISTS (SELECT 1 FROM credit_ledger WHERE reference_id = 'signup-bonus:' || NEW.user_id)
BEGIN
  UPDATE users
  SET credit_balance = credit_balance + NEW.credits,
      promo_credit_balance = promo_credit_balance + NEW.credits,
      updated_at = CURRENT_TIMESTAMP
  WHERE user_id = NEW.user_id;

  INSERT INTO credit_ledger (id, user_id, amount, kind, reference_id, description)
  VALUES (lower(hex(randomblob(16))), NEW.user_id, NEW.credits, 'adjustment',
          'signup-bonus:' || NEW.user_id, 'Free account credits');
END;

CREATE TRIGGER IF NOT EXISTS apply_signup_credit_increase
AFTER UPDATE OF credits ON signup_credit_grants
WHEN NEW.credits > OLD.credits
BEGIN
  UPDATE users
  SET credit_balance = credit_balance + (NEW.credits - OLD.credits),
      promo_credit_balance = promo_credit_balance + (NEW.credits - OLD.credits),
      updated_at = CURRENT_TIMESTAMP
  WHERE user_id = NEW.user_id;

  INSERT INTO credit_ledger (id, user_id, amount, kind, reference_id, description)
  VALUES (lower(hex(randomblob(16))), NEW.user_id, NEW.credits - OLD.credits, 'adjustment',
          'signup-bonus-top-up:' || NEW.user_id || ':' || NEW.credits, 'Free account credit increase');
END;

INSERT INTO signup_credit_grants (user_id, credits)
SELECT u.user_id, 4 FROM users u
WHERE NOT EXISTS (
  SELECT 1 FROM paid_beta_slots p WHERE p.user_id = u.user_id AND p.status = 'paid'
) AND NOT EXISTS (
  SELECT 1 FROM credit_ledger l WHERE l.user_id = u.user_id AND l.kind = 'purchase'
)
ON CONFLICT (user_id) DO UPDATE SET credits = excluded.credits
WHERE signup_credit_grants.credits < excluded.credits;
