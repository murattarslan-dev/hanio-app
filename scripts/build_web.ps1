# Mio Web - prod icin release build alir (cikti: build/web).
# Kullanim:  ./scripts/build_web.ps1

$Api = "https://mio-api-production-068b.up.railway.app/api/v1"
flutter build web --release --dart-define=API_BASE_URL=$Api

Write-Host ""
Write-Host "Tamamlandi. Cikti: build/web"
Write-Host "Lokal onizleme:  cd build/web ; python -m http.server 8090  (veya herhangi bir statik sunucu)"
