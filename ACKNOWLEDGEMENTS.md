# Acknowledgements

## Lewis Poulin, Canadian Meteorological Centre

The author would like to acknowledge the assistance from Mr. Lewis Poulin at
the Canadian Meteorological Center for his assistance between 2014 and 2016 in
learning more about deterministic and ensemble numerical weather forecast datasets,
summarized in part in his presentation,
["Weather Forecast Data an Important Input into Building Management Systems"](https://oaktrust.library.tamu.edu/server/api/core/bitstreams/7097814d-d58f-444b-a978-e1ae4dd6523e/content)
(ESL-IC-13-10-34), at the 2013 International Conference for Enhanced Building
Operations, Montreal, 2013 — archived by Texas A&M's Energy Systems
Laboratory, since the original `collaboration.cmc.ec.gc.ca` link (Environment
Canada's internal collaboration portal) is no longer reachable from outside
Environment Canada's own network.

## Prof. Dr. Farshad Nasrollahi, Technische Universität Berlin

The author thanks Prof. Dr. Farshad Nasrollahi, co-author of the
foundational SOLARCHVISION publication
[*Intelligent Design using Solar-Climatic Vision*](https://depositonce.tu-berlin.de/items/c091139a-09cf-44c3-99a9-6adf59f7eaf8)
(Young Cities Research Paper Series, Volume 09, 2014), for his guidance
and collaboration during the Young Cities Research Project at TU Berlin.

## Further reading
That volume's own acknowledgements, in turn, credit a wider circle of
support this project's early research grew out of: the German Federal
Ministry of Education and Research (BMBF), which funded the Young Cities
Research Project, and the German Academic Exchange Service (DAAD); TU
Berlin's Chair of Building Technology and Architectural Design and its
chairman, Prof. Dipl.-Ing. Claus Steffan, along with Prof. Dr. Rudolf
Schäfer, the Young Cities project's director; Environment Canada's
National Climate Data and Information Archive, the Iran Meteorological
Organization, and the U.S. Department of Energy, for weather and climate
data; Dr. Mohammad Yousef Nili, Dr. Mansoureh Tahbaz, Dr. Ali Namazian,
and Dr. Hadi Nadimi at Shahid Beheshti University in Tehran, and
Dr. Robert Off and Dr. Rainer E. Blum at Anhalt University of Applied
Sciences in Dessau, for their reflections on aspects of that work;
colleagues at TU Berlin and R.M.M. Solarch Studio; Hossein Farahani, for
the photography of Iran's sky, landscape, and architecture that
illustrates that volume; and Cornelia Saalmann, Sharon Heidenreich, and
büro-d, for its editing, proofreading, and layout.

This project's research draws on a far larger body of work than can be
named individually above. The References section of
[*Intelligent Design using Solar-Climatic Vision*](https://depositonce.tu-berlin.de/items/c091139a-09cf-44c3-99a9-6adf59f7eaf8)
the Young Cities Research Paper Series volume this project grew out of
runs many pages longer, citing contributors, institutions, and data
sources across decades of related work. See that volume's own reference
list for the full picture — it's where this book's (and this project's)
research is actually grounded.

## Additional research collaborators and data providers

The author also thanks
[Dr. Kaveh Rashidzadeh](https://www.linkedin.com/in/kaveh-rashidzadeh-bba3a91a/),
[Dr. Farzin Haghparast](https://www.linkedin.com/in/farzin-haghparast-2a295840/),
and Arash Hafezipour for their invaluable input during this project's
research, and **Meteonorm**/**Meteotest** (the Swiss meteorological-data
software and the company behind it) and **White Box Technologies**
(a weather-file data provider) for the weather and climate data their
tools and services have contributed to this work along the way.

## Thank you

SOLARCHVISION-BIM exists on top of other people's work — software, data,
and imagery that this project didn't create but depends on throughout. See
[THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md) for exactly what's used
and under what terms; this is the human version of that list: thank you to

- The **[Processing Foundation](https://processingfoundation.org/)** —
  [Ben Fry](https://www.linkedin.com/in/ben-fry-24a19495/), Casey Reas, [Daniel Shiffman](https://www.linkedin.com/in/danielshiffman/), [Moon Davé](https://www.linkedin.com/in/softmoonworld/), Charlotte McElwain, [Xin Xin](https://www.linkedin.com/in/xinemata/), and the Processing community — for the platform this entire project is writte]n in and built on top of.

- **[Climate.OneBuilding.Org](https://climate.onebuilding.org/)**, created
  and maintained by [Linda Lawrie](https://www.linkedin.com/in/linda-lawrie-6265b370/) and [Dru Crawley](https://www.linkedin.com/in/drucrawley/)
  — the Father of EnergyPlus! — for the free TMY/EPW weather-file archive
  this project's weather data draws on.

- **Environment and Climate Change Canada (ECCC)**
- **Meteorological Service of Canada (MSC)**
- **North American Ensemble Forecast System (NAEFS)**

- **[Open-Meteo](https://open-meteo.com/)**, **TerrainTap**, and **Esri**
  for weather-file, elevation, and satellite-imagery data.

- **[moongiant.com](https://www.moongiant.com/)**, for the precise UTC
  timestamps of December 2026's lunar phases that `MoonPosition()`'s
  `REFERENCE_NEW_MOON_EPOCH_DAY` is now calibrated against, and
  **[Almanac.com](https://www.almanac.com/)**, whose independent New
  Moon timestamp for the same date corroborated it to the minute.
  **[TheSkyLive](https://theskylive.com/)**,
  **[CalendarDate.com](https://www.calendardate.com/)**, and
  **[Calendar-12](https://calendar-12.com/)**, for real-world
  Moon-illumination figures used to verify the resulting model against
  — all via `EXPORT.EPHEMERIS.UTC`'s own verification run, December 2026.

- **[Natural Resources Canada (NRCan)](https://natural-resources.canada.ca/)**
  and **Environment and Climate Change Canada (ECCC)** for the map
  imagery and weather/climate data this project draws on.

- **Dezignus** ("Stanislav"/"Stanly") for the free people-silhouette
  vector pack this project's scale figures are drawn from.

- **Dr. Martin Isenburg** for his work — LAS,
LASzip, and the LAStools suite he created underlie this project's own
LAS point-cloud import and export, and much of the wider LiDAR/point-
cloud world besides. See
[rapidlasso.de](https://rapidlasso.de/), the company he founded, for
more on that work and its continuation.

- **[NASA](https://www.nasa.gov/)** and **NASA's Scientific Visualization
  Studio** for the Earth, Moon, and Sun imagery.

- **[Solar System Scope](https://www.solarsystemscope.com/textures/)**,
  for the planet (Mercury, Venus, Mars, Jupiter, Saturn, Uranus, Neptune)
  and Milky Way night-sky textures, based on NASA elevation and imagery
  data and distributed under a Creative Commons Attribution 4.0
  International license.

- **[OpenStreetMap](https://www.openstreetmap.org/) contributors** and the
  **[Overture Maps Foundation](https://overturemaps.org/)** for the
  building/terrain data the optional 3D import scripts can pull in.

- **[Java](https://dev.java/)** and the **[OpenJDK](https://openjdk.org/)**
  community — the runtime this entire application, and Processing itself,
  is built on.

- The **[JogAmp Community](https://jogamp.org/)** (JOGL, GlueGen) for the
  OpenGL bindings this application's 3D rendering runs on.
- The **[Apache Software Foundation](https://apache.org/)** (Commons
  Compress, Commons IO, Commons Logging, xml-commons, XML Graphics
  Commons) and the **[ANTLR](https://www.antlr2.org/)**, **[Bouncy
  Castle](https://www.bouncycastle.org/)**, **[iText](https://itextpdf.com/)**
  (2.1.7-era), and **[Kotlin](https://kotlinlang.org/)**/**[JetBrains
  Annotations](https://github.com/JetBrains)** projects, and
  **[X3DOM](https://www.x3dom.org/)** — the libraries bundled in `dist/lib/`.

- **[Claude](https://www.anthropic.com/claude)**, Anthropic's AI model,
  and the people at **[Anthropic](https://www.anthropic.com/)** who built
  it, for assistance across this project's development — optimizing and
  testing code, calibration, adding new features, fixing bugs, and writing
  documentation and inline code comments.

- **[ChatGPT](https://chatgpt.com/)** and the people at
  **[OpenAI](https://openai.com/)** who built it, for assistance improving
  parts of this project's documentation.

- The **[Stack Overflow](https://stackoverflow.com/)** community — the
  countless answered questions this project's development has, directly
  or indirectly, leaned on along the way.

- **[GitHub](https://github.com/)** and **[GitHub Actions](https://github.com/features/actions)**
  for hosting this repository and for the CI that builds, tests, and
  packages it on every push — `ci.yml`, `dist.yml`, `test-dist.yml`,
  `image-tests.yml`, and the import workflows all run on it, free of
  charge for a public repository.

- **[MuseScore](https://musescore.org/)**, the free and open-source
  notation software the `sonification-exports-and-videos.yml` workflow's own
  sonification scores are engraved and rendered through end to end —
  every exported `.musicxml`'s notated page images, rendered audio, and
  cursor-position data all come from its command-line interface.

- **[FFmpeg](https://ffmpeg.org/)**, the free and open-source
  multimedia framework that same workflow's own video assembly runs
  on throughout — compositing the animated score and audio into the
  final sonification video, and analyzing that audio to keep the
  video's own timing accurate.

- And everyone who's filed an issue, opened a pull request, starred the
  repository, or just used SOLARCHVISION-BIM and shared feedback — an
  open-source project like this one keeps going because people care
  enough to use it and help make it better. Thank you.

---

This list is kept by hand and almost certainly incomplete somewhere. If
your name, project, or work should be here and isn't, please
[open an issue](https://github.com/archmoj/solarchvision_bim/issues) or a
pull request — it'll be added.
