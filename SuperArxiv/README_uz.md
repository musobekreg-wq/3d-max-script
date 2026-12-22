# SuperArxiv v1.0

Tanlangan obyektlarni ular ishlatgan hamma fayllar (tekstura, proxy, IES, XRef) bilan bitta `.zip` ga yig'adi. Ochiq sahna va asl fayllar o'zgarmaydi. Max'ning o'z arxivatori (`maxzip.exe`) ishlatilmaydi.

## Ishlatish
1. 3ds Max: **Scripting > Run Script...** > `SuperArxiv.ms`. Keyin **Customize > Customize User Interface > Category: "Musobek Tools" > "SuperArxiv"** ni toolbarga qo'yish mumkin.
2. Obyektlarni tanlang.
3. Nom va papkani tekshirib, **ARXIVLASH** ni bosing.

## Arxiv ichida
- Faqat tanlangan obyektlar saqlangan `.max` fayl va hamma fayllar bitta papkada. ZIP ni to'liq oching, keyin `.max` ni oching.
- `.max` ichidagi yo'llar faqat fayl nomiga almashtiriladi, Max ularni `.max` turgan papkadan topadi.
- `_hisobot.txt`: topilmagan, o'qilmagan yoki nomi o'zgargan fayllar ro'yxati.

## Muammoli holatlar
| Holat | Nima bo'ladi |
|---|---|
| Tekstura topilmadi | Ish to'xtamaydi, hisobotga yoziladi. "Izlash" papkasi berilsa, nomi bo'yicha o'sha yerdan qidiriladi |
| Turli papkalarda bir xil nomli teksturalar | Ikkinchisi `nom_2.jpg` bo'ladi, `.max` ichida ham yangilanadi |
| O'chiq tarmoq papkasi | Bir marta tekshiriladi, keyin undagi fayllar kutilmaydi |
| UDIM va IFL | Hamma bo'lak va kadrlar olinadi |
| Shu nomli arxiv bor | Ustiga yozilmaydi, `nom_2.zip` yaratiladi |
| Yozish yarmida uzildi yoki bekor qilindi | Chala arxiv qolmaydi |

Tugagach arxivdagi har bir faylning hajmi asl fayl bilan solishtiriladi.
