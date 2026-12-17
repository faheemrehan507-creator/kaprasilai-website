// Supabase project ki settings (Project Settings > API Keys / Data API).
// Khaali chhorein to app "Demo mode" mein chalegi (data sirf isi phone mein).
// Note: sirf "publishable / anon" key yahan — "secret / service_role" key KABHI yahan na daalein.
window.KS_CONFIG = {
  SUPABASE_URL: "https://lxeckkachdqyvdklpayv.supabase.co",
  SUPABASE_ANON_KEY: "sb_publishable_o91TWW4azLAWf4WkKCi7QA_n_wLvw34",
  ADMIN_WHATSAPP: "923235449591", // darzi fees / madad ke liye is number par raabta karega

  // Fees (Rs). REGISTRATION_FEE 0 = registration fees nahi li jayegi.
  REGISTRATION_FEE: 0,
  // Registration free hai; fees ka banner tab aaye jab darzi itne order likh le:
  FEE_AFTER_ORDERS: 1,
  // Darzi yahan fees bhejega. Misaal:
  // { method: "JazzCash", number: "03XXXXXXXXX", title: "Account holder ka naam" }
  PAYMENT_ACCOUNTS: []
};
