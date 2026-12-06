# Acknowledgements

grib2_solarchvision exists on top of other people's and
organizations' open data and software. This is a short, human
version of that list - see `solarchvision_bim`'s own
[ACKNOWLEDGEMENTS.md](../../ACKNOWLEDGEMENTS.md) for the fuller
acknowledgement of the solar-climatic research this project's own
[post-processing](README.md#post-processing) step is built on.

## Mr. Lewis Poulin, Canadian Meteorological Centre

If one person deserves a section of his own here rather than a line
in a list, it's Lewis Poulin. Between 2014 and 2016, Mr. Poulin, of
the Canadian Meteorological Centre, gave the author his time to help
make sense of deterministic and ensemble numerical weather forecast
datasets - the same CMC domains this project exists to fetch and
decode: GDPS, GEPS, RDPS, REPS, and HRDPS among them. That assistance
is summarized in part in his own presentation,
["Weather Forecast Data an Important Input into Building Management
Systems"](https://oaktrust.library.tamu.edu/server/api/core/bitstreams/7097814d-d58f-444b-a978-e1ae4dd6523e/content)
(ESL-IC-13-10-34), given at the 2013 International Conference for
Enhanced Building Operations in Montreal - archived by Texas A&M's
Energy Systems Laboratory, since the original
`collaboration.cmc.ec.gc.ca` link (Environment Canada's internal
collaboration portal) is no longer reachable from outside
Environment Canada's own network.

Everything this project does - the domain table in `App.java`, the
forecast-hour windows, the retry and optional-layer logic, the whole
premise that these datasets are worth decoding at their own native
resolution rather than settling for a bulletin - rests on an
understanding of deterministic and ensemble forecast data that
started with his willingness to explain it. Thank you, Mr. Poulin.

## Other thanks

- **Environment and Climate Change Canada (ECCC)** and the
  **Meteorological Service of Canada (MSC)**, for publishing
  CanSIPS, GDPS/GEPS, RDPS/REPS, HRDPS, GDWPS/RDWPS, RDPA/HRDPA, and
  the Montreal-Trois-Rivières SHOP hydrological data openly on MSC
  Datamart, free of charge.
- **NOAA/NCEP**, for publishing GFS, HRRR, the NAM nests, RAP, GEFS,
  and GLWU openly on NOMADS, free of charge.
- **ECMWF**, for publishing IFS openly through its own open-data
  program.
- The **[Processing Foundation](https://processingfoundation.org/)**,
  for the language and platform this application is written in.
- **[Java](https://dev.java/)**, the **[OpenJDK](https://openjdk.org/)**
  community, and **[Gradle](https://gradle.org/)**, for the runtime
  and build tooling this project's own Java/Gradle port runs on.
- **[GitHub](https://github.com/)** and
  **[GitHub Actions](https://github.com/features/actions)**, for
  hosting this repository and running its export, render, and test
  workflows free of charge for a public repository.
- **[Claude](https://www.anthropic.com/claude)**, Anthropic's AI
  model, for assistance across this project's development - fixing
  bugs, hardening the CI pipeline, adding features, and writing
  documentation and inline code comments.
- And everyone who files an issue, opens a pull request, or just uses
  this project and shares feedback. Thank you.

This list is kept by hand and likely incomplete somewhere. If your
name, project, or work should be here and isn't, please open an
issue or a pull request - it'll be added.
