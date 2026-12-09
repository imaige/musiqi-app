# MusiqiApp-i iPhone-a qurmaq (bir defelik)

Teleb: iOS 15 ve ya daha yeni versiya, telefonda sifre olmalidir. Windows PC (64-bit), USB kabel, Wi-Fi.
Mobil internetle bu qurulus islemir, Wi-Fi lazimdir.

## A. PC-de (bir defe)

1. iTunes qur: https://www.apple.com/itunes/download/win64
   Alinmasa, Microsoft Store-dan qur: https://apps.microsoft.com/store/detail/9PB2MZ1ZMB1S
2. iloader qur: https://github.com/nab138/iloader/releases/latest/download/iloader-windows-x64.msi
   Yalniz bu resmi linkden yukle.

## B. iPhone-da hazirliq

3. App Store-dan **LocalDevVPN** qur: https://apps.apple.com/app/localdevvpn/id6755608044

## C. SideStore-u qurmaq

4. iPhone-u kabel ile PC-ye qos. Telefonda "Trust" bas, sifreni daxil et.
5. PC-de iloader-i ac. Apple ID ile gir (boyuk ve kicik herfler ferqlenir). 2FA kodu gelse, daxil et.
6. iloader-de oz telefonunu sec, sonra **Install SideStore (Stable)** bas.
7. iPhone-da: Settings > General > VPN & Device Management > Developer App > oz Apple ID-ni sec > **Trust** bas.
   iOS 18 ve yenisinde bu duyme **Allow & Restart** adlanir. Bassan, telefon sifre isteyecek.
8. iPhone-da: Settings > Privacy & Security > en asagi > **Developer Mode** ac. Telefon yeniden yuklenecek.
9. LocalDevVPN-i ac ve **Connect** bas. "Allow VPN Configurations" sorussa, **Allow** bas.
10. SideStore-u ac, iloader-de istifade etdiyin Apple ID ile gir.
11. "My Apps" bolmesinde SideStore-un yanindaki **7 DAYS** yazisina toxun. Sertifikat sorussa, **Yes / Refresh Now** bas.

## D. MusiqiApp-i elave etmek

12. iPhone-da **Safari**-ni ac ve bu linke kec:
    `sidestore://source?url=https://imaige.github.io/musiqi-app/source.json`
    SideStore acilacaq ve "MusiqiApp" menbesini elave etmeyi teklif edecek. **Add** bas.
13. SideStore > Browse > MusiqiApp > **Free / Install** bas.

## E. Yenilenme (avtomatik)

- Her yeni versiyani GitHub ozu yigir. SideStore-da "Updates" bolmesinde gorunur, orada **Update** basmaq kifayetdir.
- Pulsuz Apple ID ile proqramin imzasi 7 gun kecerlidir. Yenilemek ucun LocalDevVPN qosulu olmalidir.
  En rahat yol: LocalDevVPN-i hemise qosulu saxla. Bu VPN internet trafikini hec yere gondermir, yalniz telefonun icinde isleyir.
- Telefonun iOS-unu yenileyenden sonra SideStore xeta vere biler ("pairing file"). O halda:
  telefonu kabel ile PC-ye qos > iloader > **Delete Stored Pairing** > telefonu sec, telefonda Trust bas > **Manage Pairing File** > SideStore-un yaninda **Place** bas.

## Problem olsa

Mene ekranda gorduyun xeta yazisini gonder, men duzeldim.
