# Mio Web - prod API'ye baglanarak Edge'de calistirir.
# Kullanim:  ./scripts/run_web.ps1
# Not 1: Web debug'da kReleaseMode=false oldugu icin API_BASE_URL'i acikca veriyoruz.
# Not 2: Sabit bir profil klasoru kullaniyoruz; boylece localStorage (token) her
#        calistirmada korunur ve tekrar login gerekmez.

$Api = "https://mio-api-production-068b.up.railway.app/api/v1"
$ProfileDir = "$env:LOCALAPPDATA\MioWebProfile"

flutter run -d edge --dart-define=API_BASE_URL=$Api "--web-browser-flag=--user-data-dir=$ProfileDir"
