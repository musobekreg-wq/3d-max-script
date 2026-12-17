# ChizmaRender v1.0 (Corona 12 uchun)

Sahnani bitta tugma bilan ishchi chizma uslubida render qiladi: qora konturlar va oq yoki och rangli to'ldirish. Render tugagach materiallar, chiroqlar va Corona sozlamalari avvalgi holatiga qaytariladi.

## O'rnatish
1. `ChizmaRender.ms` faylini doimiy papkaga qo'ying, masalan `C:\Program Files\Autodesk\3ds Max 20XX\scripts\`.
2. 3ds Max: **Scripting > Run Script...** orqali faylni oching (yoki faylni viewportga sudrab tashlang).
3. Oyna ochiladi. Bir marta ishga tushirgandan keyin **Customize > Customize User Interface > Category: "Musobek Tools" > "Chizma Render"** ni toolbarga qo'yish mumkin.

## Ishlatish
1. Renderer **Corona** bo'lishi kerak.
2. Chizma uchun kamera yoki **Front/Left** ortografik ko'rinishni faol qiling. Devor razvertkasi uchun Target/Free Camera'da **Orthographic Projection** yoqilgani eng yaxshi natija beradi. Oldidagi devorni kesish uchun kameraning **Clipping Planes** dan foydalaning.
3. Render o'lchami **Render Setup** dagi Width/Height dan olinadi.
4. Rejimni tanlab, **CHIZMA RENDER** ni bosing.

## Sozlamalar
| Sozlama | Ma'nosi |
|---|---|
| Faqat chiziq | Oq qog'oz + qora konturlar (eng tez) |
| Yassi rang | Materiallar rangi va teksturasi yorug'liksiz, chizmadagidek |
| Oq maket + yorug'lik | Hammasi oq, soya va yorug'lik bilan (shisha saqlanadi) |
| Asl render | Odatdagi Corona render ustiga konturlar |
| Rangni oqartirish % | Rangni och qiladi (30% = chizmadagi och ranglar) |
| Qalinlik (px) | Chiziq qalinligi |
| Qirra sezgirligi | Ko'paytirsangiz, kichik burchakli qirralar ham chiziladi |
| Chiziq silliqligi | 2x tavsiya etiladi. 3x silliqroq, lekin sekinroq |
| Chiziqlarni alohida PNG | Faqat konturlar, shaffof fonda (Photoshop uchun) |

Natija `..._chizma_<sana>.png` nomi bilan tanlangan papkaga saqlanadi va oynada ko'rsatiladi.

## Maslahatlar
- Molding va devor **alohida obyekt** bo'lsa, ular orasidagi chiziq aniq chiqadi.
- Silliq yuzalarda ortiqcha chiziq chiqsa: Smooth (smoothing groups) qo'llang yoki Qirra sezgirligini kamaytiring.
- Chiziq chiqmagan joy bo'lsa: Qirra sezgirligini oshiring.
- Xato bo'lsa sahna avtomatik tiklanadi. Baribir kerak bo'lsa **Edit > Fetch** (skript ishdan oldin Hold qiladi).
