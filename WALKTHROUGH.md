# Wayfarer — code walkthrough and why WebPilot can't read it

A runnable study copy of `https://github.com/Alex132109/wayfarer.git`.

- App entry point: `app/app.py` (911 lines)
- Business logic: `src/*.py` (18 modules)
- Tests: `tests/test_wayfarer.py`
- Data: `data/*.csv`
- Run: `.venv\Scripts\python -m streamlit run app\app.py` (or `.\run-wayfarer.ps1`)

## What the app does

Wayfarer is an AI trip planner. You give it a start point, an end point, a number of
days, interests (or exact stops), a budget style, transport mode, diet and phobias.
It returns a day-wise itinerary with a route on a map, distance per leg, budget,
hotel/food picks, a time-boxed daily guide, and weather at each stay.

It is **one Streamlit script** (`app/app.py`) plus plain Python modules in `src/`.
There is no HTML file, no JavaScript, no React, no build step.

## How a request flows

```
app/app.py (UI + inputs)
   │
   ├─ src/data_loader.py     load + clean CSV datasets, haversine, OSRM road matrix
   ├─ src/recommender.py     TF-IDF + cosine similarity content-based recommender
   ├─ src/itinerary.py       TripPlanner: recommend → corridor filter → route → stays
   │     ├─ src/router.py    greedy detour + 2-opt (one-way), cheapest insertion (loop)
   │     ├─ src/trip_money.py    budget: styles, ₹/km transport, 10% emergency fund
   │     ├─ src/food_recommender.py  hotels/food, diet hard filter
   │     ├─ src/daily_guide.py  day-by-day times, meal caps, essentials
   │     └─ src/trip_plan.py    editable plan, recompute on edit/skip
   ├─ src/exports.py         Google Maps links, .ics calendar, saved HTML trip
   ├─ src/weather.py         OpenWeather at stay towns
   ├─ src/osm_places.py      Overpass API POIs for any city
   ├─ src/accounts.py        JSON signup/login + trip history
   ├─ src/squads.py          group expenses, splits, balances
   ├─ src/companion.py       language packs, quiz, SOS card, battery buddy
   └─ src/commerce.py        eSIM, hotel booking, cab picks, demo payments
```

## Example run (Meghalaya round trip, 5 days)

```
Berhampur → Sohra → Mawsynram → Umiam Lake → Shillong → Laitlum Canyon
→ Nongriat root bridge → Dawki → Mawlynnong → Krem Chympe → Krang Suri
→ back to Berhampur
```

2,800 km total using real OSRM road distances; stay days distributed 1/1/1/1/1
from the curated `suggested_days` column.

### app/app.py

- `st.set_page_config(..., layout="wide")` at the top.
- Two embedded CSS strings (`CSS`, `DARK_CSS`) injected with `st.markdown(..., unsafe_allow_html=True)`,
  plus a `HERO` HTML block.
- Sidebar inputs: dataset (India/world), selection mode, origin/destination, days,
  travellers, trip style, transport mode, month, diet, phobia filters.
- On **Plan my trip**: calls `planner.plan()` (interest mode) or `planner.plan_explicit()`
  (exact-stops mode), stores the result in `st.session_state["last_plan"]` because
  Streamlit re-runs the whole script on every widget change.
- Renders: metric cards, `st.map`, stop-by-stop route HTML, budget, daily guide,
  live weather, then tabs for Account, Squad & money, Companion, Book & pay,
  and "Any city on Earth" (OSM POIs).
- There is also a dark-mode toggle that swaps the injected CSS.

### src/data_loader.py

- Finds the right CSV (`find_data_file`), loads it with pandas, cleans coordinates
  and standard columns, drops bad rows.
- `haversine_km` for straight-line distance.
- `road_distance_matrix` uses OSRM when the network allows; otherwise the router
  falls back to straight-line km.

### src/recommender.py

Content-based filtering:

1. Each place's `categories + description` text becomes a TF-IDF vector.
2. The user's interests become a vector with the same vectorizer.
3. Score = cosine similarity; return the top N.

No trained model file, no server — scikit-learn runs in-process.

### src/itinerary.py — the brain

- `TripPlanner` wires recommender + router.
- **Corridor filter**: drop a candidate if visiting it adds more than
  `max_extra_ratio` (default 60%) of the direct origin→destination distance.
  If too few candidates remain, widen the search and keep the smallest detours.
- **Hybrid score** for the final choice:
  `0.55 interest + 0.20 rating + 0.15 season + 0.10 proximity`.
- **Stay allocation**: curated `suggested_days` per place distributed across the
  trip with the largest-remainder method so days add up exactly.
- `plan()` = interests; `plan_explicit()` = exactly the stops you picked,
  including round trips when start == end.

### src/router.py

Route ordering without a TSP solver:

- One-way: greedy detour rule `km(current→place) + km(place→dest)`, then 2-opt
  uncrossing while endpoints stay fixed.
- Round trip: cheapest insertion into the loop, then 2-opt with the origin fixed.
- Uses the real OSRM road matrix when available, straight-line otherwise.

### src/trip_money.py

Pure arithmetic budget engine:

- 6 styles (budget 0.60× … super-luxury 4.50×).
- Base per-person/day food + local transport + misc; stay per room/night.
- Transport rates per km (car, cab, bike, bus, train, flight, mixed).
- Adds a 10% emergency fund.

### The other modules

- `food_recommender.py` — hotel and food scoring, hard diet filter.
- `daily_guide.py` — time-boxed day plans, meal caps, essential items.
- `trip_plan.py` — mutable plan object that recomputes cost/route when you edit or skip.
- `exports.py` — Google Maps URLs, ICS calendar export, save-trip HTML.
- `accounts.py` — JSON-file signup/login and trip history.
- `squads.py` — group creation, expense split, balances.
- `companion.py` — language phrase packs, quiz, SOS card, battery advice, leaderboard.
- `commerce.py` — eSIM catalogue, hotel booking, cab recommendation, demo payment flow.
- `osm_places.py` — Overpass API to pull POIs for any city on Earth.
- `weather.py` — OpenWeather forecast at stay towns.

## Why WebPilot rejects this repo

WebPilot's analyzer (`packages/analysis-engine/src/workspace-detector.ts`) only
recognizes these site shapes:

| Detected as | Signal |
|---|---|
| static HTML | `index.html` |
| Next.js | `next` dependency |
| Astro | `astro` dependency |
| Vite/React | `vite` dependency |
| Create React App | `react` + `react-scripts` |

Wayfarer has none of those:

```
requirements.txt   → streamlit, pandas, numpy, scikit-learn, pytest…
app/app.py         → Python entry point
src/*.py           → Python logic
HTML files: 0
package.json: 0
JSX/TSX files: 0
```

That is the entire reason for the 422. It is not a bug, a branch problem,
or a permissions problem.

Three deeper reasons it cannot work even with Docker:

1. **The UI does not exist in source.** Streamlit builds the DOM at runtime from
   Python calls (`st.selectbox`, `st.map`, `st.tabs`) over a WebSocket. There are no
   HTML/JSX documents with text nodes to patch.
2. **The markup is inside Python strings.** The only HTML is in `CSS`, `DARK_CSS`,
   `HERO` and helper functions that return HTML strings. Editing those is editing
   Python string literals, not a frontend source tree.
3. **Preview/runtime mismatch.** WebPilot previews static files or an npm dev server
   inside its Docker sandbox. Wayfarer needs Python 3.12 + pip install + Streamlit
   on port 8501. The sandbox image only knows Node.

So the tool's editing model (find an HTML/JSX text span, patch it, re-render)
has nothing to attach to here. Supporting Wayfarer would mean a separate
Python/Streamlit analyzer, a Python-safe patch engine, and a Python preview
container — a new capability, not a config change.
