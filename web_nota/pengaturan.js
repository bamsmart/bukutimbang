// Alamat server untuk semua halaman di folder ini. Isi dua nilai di bawah saat
// halaman dipasang. Keduanya boleh dilihat umum. Jangan pernah menaruh kunci
// `service_role` di sini.
(function () {
  const alamatSupabase = ""; // contoh: https://abcd.supabase.co
  const kunciUmum = ""; // "publishable key" atau "anon key"

  const alamat = alamatSupabase.replace(/\/+$/, "");
  if (!alamat) return;
  window.BUKUTIMBANG_SUPABASE_URL = alamat;
  window.BUKUTIMBANG_SUPABASE_ANON_KEY = kunciUmum;
  window.BUKUTIMBANG_API_BASE = alamat;
  window.BUKUTIMBANG_FUNCTIONS_URL = alamat + "/functions/v1";
  window.BUKUTIMBANG_OWNER_API = alamat + "/functions/v1/halaman-pemilik";
  window.BUKUTIMBANG_VERIFY_API = alamat + "/functions/v1/pembenaran-nota-luar";
  window.BUKUTIMBANG_AUTH_URL = alamat + "/auth/v1/authorize";
  window.BUKUTIMBANG_GOOGLE_AUTH_URL = alamat + "/auth/v1/authorize?provider=google";
})();
