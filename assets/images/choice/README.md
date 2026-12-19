# Choice photos

Studio photos for choice tiles (BHK size, food, smoking, cooking, amenities
and so on), in the same style as `assets/images/category/`: one object,
3/4 view from slightly above, soft studio light, background removed,
transparent WebP, longest side 320 px.

Name each file `<slug>.webp` with a slug from `choicePhotoSlugs` in
`lib/ui/kit/choice_photos.dart`, then add the slug to
`lib/ui/kit/choice_photo_files.dart`. `tool/images/choice_photos.json` says
what each picture shows. Note the source of each file here.

## Making them

Pictures made by the `tile-images` workflow (`set=choice`, started on this
branch) come from Google's Gemini image model (gemini-2.5-flash-image) with
the prompts in `tool/images/choice_prompts.json`, backgrounds removed with
rembg (isnet-general-use). The run commits the WebPs here; add each slug to
`choicePhotoFiles` afterwards.

## Made so far

Dec 18, 2026: 55 sign-up pictures from the run above (Gemini 2.5 Flash Image,
paid tier).  All are AI-made, no real
people, no logos.

Dec 19, 2026: the last 7 (1 RK, 1/2/3 BHK, shared room, house, and
Unfurnished redone as a cutaway room) from the same run, so all 62
sign-up choices have a picture.

Dec 19, 2026: 40 more (room sharing, bathroom, meals, party, amenities,
hobbies) from the same run. home_flat/villa/room/pg/flatmate are copies of
the Home tiles in assets/images/category; am_cook and am_maid are copies of
cook_hired and clean_help. prefer_not keeps its icon on purpose.
