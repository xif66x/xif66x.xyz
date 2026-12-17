# xif66x.xyz
السورس هذا اضيف فيه ادواتي معظمها انا احتاج عشان كذا اصنعها ، معظم الادوات بمساعده الذكاء الاصطناعي ممكن تشتغل ممكن م تشتغل الله اعلم .
اذا عندك فكره وحاب نجربها مع بعض تواصل معي انستا xif66x 

## صفحات الأدوات في Sileo · Tool pages

- الشرح (عربي + إنجليزي) والتوافق لكل أداة في `tools/tools.json`. عدّل النص هناك وارفع، والـ Action يبني الصفحات من جديد.
- الصور في `assets/<الأداة>/`: `icon.png` و `header.jpg` و `banner.jpg` و `screenshots/`.
- لإضافة سكرين شوت حقيقي: ارفعه في `assets/<الأداة>/screenshots/` (مثلا `01.jpg`) ويطلع تلقائيا قبل الصور التوضيحية.
- أداة جديدة: أضف لها قسم في `tools/tools.json` بنفس شكل الباقي.

Descriptions (Arabic + English) and compatibility live in `tools/tools.json`; `tools/build.py` turns them into `depictions/<slug>/depiction.json` (Sileo), `depictions/<slug>/index.html` (Zebra / Cydia / web) and `sileo-featured.json`, and adds Icon / Depiction / SileoDepiction / Header to `Packages`. The GitHub Action runs it automatically.

## تحديث أداة · Updating a tool

ارفع ملف الـ deb الجديد في `debs/` بنفس معرف الأداة (Package) ونفس المعمارية وبرقم إصدار أعلى. الـ Action يحذف النسخ القديمة تلقائيا ويحدّث `Packages` والصفحات. النسخ اللي لها نفس رقم الإصدار ما تنحذف.

Upload the new deb to `debs/` with the same Package id and Architecture and a higher Version. The Action deletes the older debs of that tool (same Package + Architecture) automatically and rebuilds `Packages` and the pages.
