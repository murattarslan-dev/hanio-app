# Hanio Web - prod API'ye baglanarak Edge'de calistirir.
# Kullanim:  ./scripts/run_web.ps1
# Not 1: Web debug'da kReleaseMode=false oldugu icin API_BASE_URL'i acikca veriyoruz.
# Not 2: Sabit bir profil klasoru kullaniyoruz; boylece localStorage (token) her
#        calistirmada korunur ve tekrar login gerekmez.
# Not 3: --web-port SABIT olmali. Flutter aksi halde her calistirmada rastgele
#        bir port secer; o origin API'nin CORS_ORIGINS listesinde olmadigi icin
#        tarayici istegi engeller ve uygulama "baglanti hatasi" verir.
#        3000, config.go'daki varsayilan izin listesinde bulunuyor. 8080 SECME:
#        lokal API (docker-compose) o portu kullaniyor, cakisir.

$Api = "https://api.hanio.app/api/v1"
$ProfileDir = "$env:LOCALAPPDATA\HanioWebProfile"
$Port = 8080

flutter run -d edge --web-port $Port --dart-define=API_BASE_URL=$Api "--web-browser-flag=--user-data-dir=$ProfileDir"
