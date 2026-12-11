# GitHub Yedekleme

`slatrap-alt` hesabındaki tüm GitHub depolarını bilgisayara yedeklemek için iki araç.

## 1. Tek tıkla yedek: `yedekle.bat` (Windows)

1. [yedekle.bat](yedekle.bat) dosyasını indirin (ya da https://slatrap-alt.github.io/portal/yedek/ sayfasındaki düğmeyi kullanın).
2. Yedeğin durmasını istediğiniz klasöre (ör. Masaüstü ya da Masaüstü\CLOUDE) koyun ve çift tıklayın.

Ne yapar:

- Tüm depoları GitHub'dan listeler.
- Her depoyu, .bat dosyasının yanındaki `GitHub-Yedek\<depo adı>` klasörüne indirir (Masaüstündeyse `Masaüstü\GitHub-Yedek`).
  - Bilgisayarda **git** kuruluysa depoyu klonlar, sonraki çalıştırmalarda yalnızca değişiklikleri çeker (geçmiş dahil tam yedek).
  - git yoksa her depoyu ZIP olarak indirip klasöre açar.
- Bitince `GitHub-Yedek\yedek-raporu.html` adlı bir HTML rapor oluşturup açar. Raporda her deponun durumu, klasörü ve varsa `index.html` dosyasının bağlantısı vardır.

### Gizli (private) depolar

Anahtar olmadan yalnızca herkese açık depolar alınır. Gizli depoları da almak için:

1. GitHub'da **Settings → Developer settings → Personal access tokens → Fine-grained tokens** bölümünden, tüm depolara **Contents: Read-only** izniyle bir anahtar oluşturun.
2. Anahtarı `token.txt` adlı bir dosyaya yapıştırıp `yedekle.bat` ile aynı klasöre koyun.

Bilgisayarda GitHub CLI (`gh`) kurulu ve giriş yapılmışsa onun anahtarı otomatik kullanılır.

`token.txt` dosyasını kimseyle paylaşmayın ve GitHub'a yüklemeyin.

### Ayarlar

`yedekle.bat` dosyasını Not Defteri ile açıp en üstteki `AYARLAR` bölümünden kullanıcı adını (`$Kullanici`) ve klasör adını (`$KlasorAdi`) değiştirebilirsiniz.

## 2. Tarayıcıdan yedek: `index.html`

https://slatrap-alt.github.io/portal/yedek/ adresini açın. Depolar listelenir; her biri için **ZIP indir** düğmesi ve hepsini sırayla indiren **Tümünü indir** düğmesi vardır. Gizli depolar için sayfaya anahtar girilebilir. Tarayıcı gizli bir depoyu indiremezse `yedekle.bat` kullanın.
