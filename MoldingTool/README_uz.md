# MoldingTool v1.2 (3ds Max uchun devor moldinglari)

Devor razvertkasini sichqoncha bilan chizasiz, **YARATISH** ni bosasiz, moldinglar tayyor Editable Poly bo'lib chiqadi (oq material bilan, guruhda).

## O'rnatish
**Scripting > Run Script...** > `MoldingTool.ms`. Toolbarga qo'yish: **Customize > Customize User Interface > "Musobek Tools" > "Molding"**.

## Sichqoncha bilan ishlash
| Harakat | Natija |
|---|---|
| Bo'sh joyda torting | Yangi panel |
| Panelni suring | Ko'chirish |
| Panel chetidan/burchagidan torting | O'lchamini o'zgartirish |
| Ctrl + panelni suring | Nusxa olish |
| Qizil raqamga 2 marta bosing | Aniq o'lchamni yozish (eni, bo'yi, chetgacha, polgacha, shiftgacha, devor o'lchami) |
| O'ng tugma panel ustida | Nusxa, ko'zgu nusxa, devor o'rtasiga, eniga/bo'yiga bo'lish, teskari profil, o'chirish |
| O'ng tugma bo'sh joyda | Devor eni/balandligi, hammasini o'chirish |
| Reyka chizig'ini suring | Reyka balandligini o'zgartirish |

Panellar devor chetlariga, boshqa panellar qirralariga va devor o'rtasiga o'zi yopishadi. Aks holda 10 mm qadam bilan yuradi.

**Tez usul:** butun zonaga bitta katta panel chizing, o'ng tugma > **Eniga bo'lish > 3 ta (1 : 3 : 1)**. Panellar orasidagi masofa 100 mm bo'ladi, keyin sichqoncha bilan to'g'rilash mumkin.

## Chapdagi tanlovlar
Panel tanlangan bo'lsa, o'shanga qo'llanadi. Tanlanmagan bo'lsa, keyingi chiziladigan panellar uchun ishlatiladi.
- **Profil**: 9 ta tayyor uslub yoki **Sahnadan tanlash...** (Front ko'rinishida chizilgan yopiq spline: X = eni, Y = devordan chiqishi, devor pastda).
- **Hajmi**: profil eni x chuqurligi (25x12 dan 80x40 gacha).
- **Burchak**: to'g'ri, qiya, yumaloq, ichki yoy, pog'onali, ravoq.
- **Ramka**: 1, 2 (qo'sh ramka) yoki 3 ta.
- **Devor**: plintus, karniz, gorizontal reyka (yoqish/o'chirish).

## Evroplast katalogi (v1.2)
- **Evroplast katalogi...** tugmasi rasmli tanlash oynasini ochadi (Sweep profillari kabi). Har bir profil rasmining tagida kodi va o'lchami yozilgan, masalan `1.51.302  60 x 25`.
- Yuqorida turini tanlaysiz (Moldinglar, Karnizlar, Plintuslar) va kod bo'yicha qidirasiz. 2 marta bossangiz darhol tanlanadi.
- Ichida 89 ta molding (1.51.xxx), 87 ta karniz (1.50.xxx) va 8 ta plintus (1.53.xxx) bor.
- Molding tanlansa, tanlangan panelga qo'yiladi (o'lchami katalogdan olinadi). Devor bo'limidagi plintus va karniz tugmalari o'z katalogini ochadi. O'ng tugma bilan bossangiz standart profilga qaytadi.
- **Muhim:** kodlar va o'lchamlar (eni x qalinligi, karnizda devordagi balandligi x shiftdagi eni) haqiqiy katalogdan olingan. Kesim shakli esa shu o'lchamlarga mos klassik shakl bo'lib, zavod chizmasining aniq nusxasi emas. Aniq shakl kerak bo'lsa, katalogdagi chizma bo'yicha spline chizib, **Profil > Sahnadan tanlash...** orqali ishlating.

**Saqlash / Ochish** devor sxemasini `.mld` faylga yozadi.

## Yaratilganda
Devor **Front** ko'rinishida, chap-past burchagi (0,0,0) da yaratiladi, molding -Y tomonga chiqadi. Guruhni kerakli devorga ko'chirib, burab qo'yasiz.

## Eslatma
Agar xato chiqsa, MAXScript Listener (F11) dagi xabarni yuboring.
