# CeilingTool v2.3 (3ds Max uchun potolok yasovchi)

Yangi interfeys siz tanlagan 2-variant asosida qilindi: to'q tema, sathlar ro'yxati, rasmli karniz katalogi va razrez. **YARATISH** ni bossangiz gipsokarton potolok Editable Poly bo'lib, karnizlar va Corona chiroqlari bilan birga yaratiladi.

## O'rnatish
**Scripting > Run Script...** > `CeilingTool.ms`. Toolbarga qo'yish: **Customize > Customize User Interface > "Musobek Tools" > "Potolok"**. Oyna 1120 x 700, noutbuk ekraniga sig'adi.

## v2.3 da yangi: tayyor potolokni sahnadan olish (Archuz)
Archuz'dan 3ds Max'ga kelgan potolokni skriptga ko'chirib, keyin uni tahrirlab qayta yaratish mumkin.
1. Sahnada potolok obyektini tanlang. Agar potolok boshqa narsalar bilan bitta obyekt bo'lib kelgan bo'lsa, Editable Poly ichida (Polygon yoki Element rejimida) faqat potolok poligonlarini belgilang.
2. Oynaning tepasidagi **Sahnadan** tugmasini bosing (yoki rejada o'ng tugma > "Butun potolokni sahnadan olish"). Hech narsa tanlanmagan bo'lsa, skript obyektni bosib tanlashni so'raydi.
3. Skript **pol balandligini (Z)** taxmin qiladi va so'raydi. To'g'ri bo'lsa OK bosing, bo'lmasa to'g'ri raqamni yozing.
4. Oynaga xona konturi, har bir sathning shakli, o'lchami va plitadan pastga masofasi ko'chadi. To'g'ri burchakli sathlar oddiy to'rtburchak bo'ladi, boshqa shakllar (L shakl, egri, oval) **Erkin shakl** bo'lib keladi. Ularni ham surish, o'lchamini o'zgartirish mumkin.
5. Endi odatdagidek ishlaysiz: LED, karniz, spot, yangi sathlar qo'shasiz.
6. **YARATISH** bosilganda potolok aynan asl potolok turgan joyga (X, Y va Z bo'yicha) tushadi. Asl obyektni yashirib qo'ying, ikkalasi ustma-ust bo'ladi.

Qanday o'qiladi: potolokning pastga qaragan yuzalari balandligi bo'yicha guruhlanadi. Har bir balandlikdagi sirtning tashqi chegarasi bitta sath bo'ladi, eng kattasi asosiy sath. Pol balandligi `.ptl` faylda ham saqlanadi. LED nisha va karnizlar avtomatik aniqlanmaydi, ularni o'zingiz yoqasiz.

## v2.2 da yangi
- **Silliq aylanalar.** Reja sarlavhasida **Seg 30** tugmasi bor. Bu yumaloq burchakning har 90 gradusiga nechta segment berilishini bildiradi (oval uchun 4 barobar, ya'ni 120). Bosib boshqa raqam yozishingiz mumkin (2 dan 200 gacha). Karnizlar ham shu segmentlar bo'yicha sweep qilinadi. Qiymat `.ptl` faylda saqlanadi.
- **Yagona snapping tizimi.** Sarlavhadagi **Snap** tugmasi yoqib o'chiradi. Yoqilganda sath chizish, surish, o'lcham o'zgartirish, spot, lyustra va chiziqli chiroq qo'yishda element yaqin turgan narsaga yopishadi: xona chetlari va markazi, xona burchaklari, boshqa sathlarning qirralari va markazlari, boshqa spotlar, chiziqli chiroq uchlari va o'rtasi. Yopishganda firuza rangli uzuq chiziq chiqadi, shunda ikki spotni bir chiziqqa qo'yish oson bo'ladi. Yopishadigan narsa bo'lmasa to'r (grid) bo'yicha yuradi.
- **Smoothing artefaktlari.** Yaratishda barcha smoothing guruhlar tozalanib, 30 gradusli Auto Smooth qayta beriladi. Tekis shift va tik devorlar endi bitta guruhda emas, shuning uchun qorong'i dog'lar va g'alati soyalar yo'qolishi kerak. Karnizlarga 35 gradus ishlatiladi.

## v2.1 da yangi
- **Tanlash** rejimi (birinchi tugma, oyna shu rejimda ochiladi). Bosib tanlaysiz, Shift yoki Ctrl bilan qo'shasiz. Bo'sh joyda tortsangiz ramka bilan tanlanadi. Tanlanganlarni birga surasiz, **Delete** o'chiradi, **Esc** tanlovni bekor qiladi. Bu rejimda bosganda yangi potolok chizilmaydi.
- **Spot / Lyustra modeli sahnadan.** Spot yoki Lyustra rejimini yoqing, reja sarlavhasidagi **Model** tugmasini bosing va sahnadagi obyektni tanlang (guruh ham bo'ladi). Yaratishda har bir nuqtaga shu modelning instance'i qo'yiladi. Modelning pivoti shiftga tegadigan nuqtada bo'lishi kerak. O'ng tugma bossangiz standart spotga qaytadi. Model tanlanganda Corona chirog'i qo'shilmaydi, chunki modelning o'z chirog'i bo'ladi deb hisoblanadi.
- **Karniz sahnadan.** Karniz profillaridagi birinchi plitka **Sahnadan...**. Uni bosib Front ko'rinishida chizilgan yopiq splaynni tanlang: chap tomoni devor, tepasi shift bo'lishi kerak. Profil sath qirrasi bo'ylab sweep qilinadi. Boshqa splayn tanlash uchun plitkani o'ng tugma bilan bosing.
- **Razrezni sichqoncha bilan o'zgartirish.** Kvadrat nuqtani sursangiz sath balandligi ham, qirrasi ham o'zgaradi. Gorizontal chiziqni sursangiz faqat balandlik o'zgaradi, pog'onaning tik chizig'ini sursangiz faqat o'lcham o'zgaradi. Razrezda karnizlar kesimi va LED nisha (cho'ntak, lab, lenta) haqiqiy o'lchamda ko'rinadi.
- **Mesh artefaktlari tuzatildi.** Potolok endi ichma-ich qutilardan emas, bitta toza sirtdan yasaladi: pastga qaragan shift yuzalari, pog'ona devorlari va LED cho'ntaklari. Ichida yashirin yuzalar qolmaydi, choklar payvandlangan.

## Oyna tuzilishi
**Tepada:** Xona **Kenglik / Uzunlik / Balandlik** (plita). Qiymatni yozib Enter bosasiz: `5.2`, `5.20 m` yoki `5200` bo'lishi mumkin. Keyin **Ochish**, **Saqlash** (`.ptl`), **Sahnadan**, **Corona** (chiroqlar) va rejimlar: **Tanlash | Kontur | Spot | Lyustra | Chiziqli chiroq**.

**Chapda: Yuqoridan ko'rinish (reja)**
- G'ildirak bilan zoom qilasiz, o'rta tugma bilan tortib surasiz. Sarlavhadagi **Moslash**, **+**, **-** tugmalari ham bor, **?** yordamni ochadi.
- Sarlavhadagi **Yangi shakl** tugmalaridan shakl tanlanadi: to'rtburchak, yumaloq burchak yoki oval. Keyingi chiziladigan sath shu shaklda bo'ladi, tanlangan sathning shakli ham shunga o'zgaradi.
- **Kontur** rejimida bo'sh joyda tortsangiz yangi sath chiziladi. Sathni sursangiz ko'chadi (ichidagi sathlar va chiroqlar ham birga ko'chadi). Chetidan tortsangiz o'lchami o'zgaradi, Ctrl bilan sursangiz nusxa olinadi.
- **Spot** va **Lyustra** rejimida bosib qo'yasiz. **Chiziqli chiroq** rejimida tortib chizasiz.
- Qizil o'lchamga 2 marta bossangiz aniq raqamni yozasiz. O'ng tugma menyu ochadi.

**O'ngda: Sathlar** (Photoshop qatlamlaridek)
| Qism | Nima qiladi |
|---|---|
| Ko'z | Sathni yashirish. Yashirilgan sath yaratilmaydi |
| Shakl rasmi | Bossangiz shakl almashadi |
| `0.12 m` | Plitadan pastga masofa. Bossangiz aniq raqam (mm) yoziladi, ustida g'ildirak aylantirsangiz 10 mm (Shift bilan 50 mm) o'zgaradi |
| LED | Yashirin LED nisha (cho'ntak + lenta) |
| Karniz | Sath qirrasidagi karniz. **Sath 1** karnizi devor bo'ylab yuradi |

Sarlavhadagi **+** tanlangan sath ichiga yangi sath qo'shadi, **-** tanlangan sathni o'chiradi. Ro'yxat ko'p bo'lsa g'ildirak bilan aylantirasiz.

**O'ngda pastda: Karniz profillari.** Evroplast katalogidagi karnizlar 3D rasm bilan ko'rsatiladi, ostida kodi va o'lchami yoziladi. Plitkani bossangiz karniz tanlangan sathga biriktiriladi (karnizi o'zi yoqiladi). Sahifalarni `<` `>` yoki g'ildirak bilan almashtirasiz. Har bir sath o'z karnizini oladi.

**Pastda: Razrez.** Rejadagi shtrix chiziq qayerdan o'tsa, kesim o'sha joydan olinadi. Sath tanlasangiz kesim o'sha sathning o'rtasidan o'tadi. LED bor joylar yorug' bo'lib ko'rinadi, har bir pog'ona ostida `Sath 2  0.12 m` deb yoziladi. O'ngdagi katta **YARATISH** tugmasi hammasini yaratadi.

## Yaratilganda
- Hamma narsa dunyo XY tekisligida (tepadan) yaratiladi, Z poldan o'lchanadi. Splayndan yoki sahnadan olingan xona o'z joyida, oddiy xona esa (0,0) nuqtadan boshlab yaratiladi.
- **Potolok_**: barcha sathlar bitta Editable Poly bo'ladi (oq material). **Potolok_Karniz_** va **Potolok_LED_** alohida obyektlar.
- Spotlar va ularning CoronaLight'lari **instance**: bittasining yorqinligini o'zgartirsangiz hammasi o'zgaradi. Lyustra joyida **Lyustra_joyi** nuqtasi va sfera chirog'i bo'ladi.

## Muhim
- v2.2 va v2.3 hali 3ds Max'da sinab ko'rilmagan. Xato chiqsa, MAXScript Listener (F11) dagi xabarni yoki skrinshotni yuboring.
- Eski `.ptl` fayllar ochiladi.
- Chiroqlarning yorqinligini taxminan qo'ydim, renderga qarab sozlash kerak bo'ladi.
