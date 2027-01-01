// Supabase project ki settings (Project Settings > API Keys / Data API).
// Khaali chhorein to app "Demo mode" mein chalegi (data sirf isi phone mein).
// Note: sirf "publishable / anon" key yahan — "secret / service_role" key KABHI yahan na daalein.
window.KS_CONFIG = {
  SUPABASE_URL: "https://lxeckkachdqyvdklpayv.supabase.co",
  SUPABASE_ANON_KEY: "sb_publishable_o91TWW4azLAWf4WkKCi7QA_n_wLvw34",
  ADMIN_WHATSAPP: "923235449591", // darzi fees / madad ke liye is number par raabta karega

  // Kapra Silai ke order par commission (sirf likhne ke liye; asal hisaab database ki setting commission_pct se)
  COMMISSION_PCT: 15,
  // Mahana fees: false = nahi li jati, aur fees ki koi baat app mein nazar nahi aati
  MONTHLY_FEE: false,
  // Fees (Rs). REGISTRATION_FEE 0 = registration fees nahi li jayegi (pehle 500 thi).
  REGISTRATION_FEE: 0,
  // Registration free hai; fees ka banner tab aaye jab darzi itne order likh le:
  FEE_AFTER_ORDERS: 1,
  // Darzi yahan fees bhejega. Misaal:
  // { method: "JazzCash", number: "03XXXXXXXXX", title: "Account holder ka naam" }
  PAYMENT_ACCOUNTS: [
    { method: "Easypaisa", number: "0323-5449591", title: "Faheem ur Rahman" }
  ],
  // Gahak booking (kaprasilai.pk/order): andaze ki qeemat (Rs) — asal qeemat admin confirm karta hai
  PICKUP_DROP_FEE: 200,   // rider kapra le jaye aur silne ke baad ghar de (dono taraf)
  PRICE_FROM: {
    "Shalwar Kameez": 1800, "Kurta": 900, "Waistcoat": 1500, "Pant Shirt": 1500,
    "Ladies Suit": 2500, "Bachon ka Suit": 1200, "Shirwani": 6000, "Coat": 4500, "Alteration": 200
  },
  // Special silai (sirf admin ke chune hue Special darzi). Database ki setting "prices" mein bhi yehi rakhein.
  // Order form mein tabhi nazar aati hai jab koi Special darzi order le sakta ho.
  SPECIAL_FROM: { "Special Shalwar Kameez": 2500, "Special Ladies Suit": 3550 },
  SERVICE_AREAS: ["Multan Shehar"]
};

// Hifazat: koi doosri website hamare safhe apne andar (iframe) khol kar logon ko dhoka na de sake.
if (window.top !== window.self) {
  document.documentElement.style.display = 'none';
  try { window.top.location = window.self.location.href; } catch (e) {}
}
// Aasaan PIN (123456, 111111, 121212, apne number ke hindse) qabool nahi.
window.KS_WEAK_PIN = function (pin, phone) {
  const p = String(pin), up = '01234567890', down = '09876543210';
  return /^(\d)\1+$/.test(p) || up.includes(p) || down.includes(p) || /^(\d\d)\1\1$/.test(p) || /^(\d{3})\1$/.test(p)
    || String(phone || '').replace(/\D/g, '').includes(p);
};
