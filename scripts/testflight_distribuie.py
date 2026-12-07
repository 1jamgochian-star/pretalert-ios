#!/usr/bin/env python3
"""Pune un build din App Store Connect la testerii din TestFlight, fără click-uri manuale.

  ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 (env) = cheia App Store Connect API (aceeași ca la urcare)
  python3 scripts/testflight_distribuie.py [nr_build]   (fără număr: ultimul build urcat)

Pași: așteaptă procesarea (processingState VALID, max 40 min) → declarația de criptare dacă lipsește →
build-ul în TOATE grupurile beta ale aplicației → la grupurile externe, trimitere la Beta App Review
(Apple aprobă de obicei în câteva ore; build-urile următoare ale aceleiași versiuni trec des automat).
Nu afișează adrese de email ale testerilor, doar câți sunt în fiecare grup.
"""
import json
import os
import sys
import time
import urllib.error
import urllib.request

import jwt  # pyjwt[crypto]

BUNDLE = 'ro.pretalert.app'
API = 'https://api.appstoreconnect.apple.com/v1'


def _token():
    acum = int(time.time())
    return jwt.encode({'iss': os.environ['ASC_ISSUER_ID'], 'iat': acum, 'exp': acum + 1100,
                       'aud': 'appstoreconnect-v1'},
                      os.environ['ASC_KEY_P8'], algorithm='ES256',
                      headers={'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'})


def cere(metoda, cale, corp=None, ok_cod=(200, 201, 204)):
    url = cale if cale.startswith('http') else API + cale
    r = urllib.request.Request(url, method=metoda, data=json.dumps(corp).encode() if corp else None,
                               headers={'Authorization': 'Bearer ' + _token(), 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(r, timeout=30) as f:
            txt = f.read()
            return f.status, (json.loads(txt) if txt else {})
    except urllib.error.HTTPError as e:
        txt = e.read().decode(errors='replace')
        if e.code not in ok_cod:
            return e.code, {'eroare': txt[:600]}
        return e.code, {}
    except (urllib.error.URLError, TimeoutError, OSError) as e:   # o cadere de retea nu opreste bucla de 40 min
        return 0, {'eroare': str(e)[:200]}


def main():
    nr = sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] else None
    _, d = cere('GET', f'/apps?filter[bundleId]={BUNDLE}')
    app = next(a['id'] for a in d['data'] if a['attributes'].get('bundleId') == BUNDLE)
    filtru = f'&filter[version]={nr}' if nr else ''
    build = None
    for _ in range(80):                      # 80 × 30 s = 40 min
        _, d = cere('GET', f'/builds?filter[app]={app}{filtru}&sort=-uploadedDate&limit=1')
        if d.get('data'):
            build = d['data'][0]
            st = build['attributes']['processingState']
            print(f"build {build['attributes']['version']}: {st}", flush=True)
            if st == 'VALID':
                break
            if st in ('FAILED', 'INVALID'):
                sys.exit(f'build {st} — vezi mailul de la App Store Connect')
        else:
            print('build-ul nu apare încă în App Store Connect', flush=True)
        time.sleep(30)
    else:
        sys.exit('build-ul nu s-a procesat în 40 de minute')
    bid = build['id']

    if build['attributes'].get('usesNonExemptEncryption') is None:
        cod, d = cere('PATCH', f'/builds/{bid}', {'data': {'type': 'builds', 'id': bid,
                                                           'attributes': {'usesNonExemptEncryption': False}}})
        print('declarație criptare:', cod, d.get('eroare', ''))

    _, d = cere('GET', f'/apps/{app}/betaGroups?limit=50')
    grupuri = d.get('data') or []
    if not grupuri:
        sys.exit('aplicația nu are niciun grup de testare în TestFlight')
    externe = esec = False
    for g in grupuri:
        a = g['attributes']
        _, t = cere('GET', f"/betaGroups/{g['id']}/betaTesters?limit=50")
        if a.get('isInternalGroup') and a.get('hasAccessToAllBuilds'):
            print(f"grup „{a['name']}” (intern, primește automat toate build-urile)", flush=True)
            continue
        cod, r = cere('POST', f"/betaGroups/{g['id']}/relationships/builds",
                      {'data': [{'type': 'builds', 'id': bid}]}, ok_cod=(204, 409))
        print(f"grup „{a['name']}” ({'intern' if a.get('isInternalGroup') else 'extern'}, "
              f"{len(t.get('data') or [])} testeri): build adăugat -> {cod} {r.get('eroare', '')}", flush=True)
        esec = esec or cod not in (204, 409)
        externe = externe or not a.get('isInternalGroup')
    if externe:
        cod, r = cere('POST', '/betaAppReviewSubmissions',
                      {'data': {'type': 'betaAppReviewSubmissions',
                                'relationships': {'build': {'data': {'type': 'builds', 'id': bid}}}}},
                      ok_cod=(201, 409))
        print('Beta App Review (grupuri externe):', cod, r.get('eroare', '') or 'trimis / deja trimis')
        esec = esec or cod not in (201, 409)
    if esec:
        sys.exit('cel putin un pas a esuat (vezi mai sus) — testerii NU vad build-ul')


if __name__ == '__main__':
    main()
