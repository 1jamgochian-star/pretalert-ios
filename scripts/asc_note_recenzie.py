#!/usr/bin/env python3
"""Scrie notele pentru recenzorul Apple (App Review Information → Notes) din store/REVIEW_NOTES_2.1.md.

  ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 (env) = cheia App Store Connect API
  python3 scripts/asc_note_recenzie.py [versiune, implicit 1.0]

Textul trimis = fișierul de la „1. SCREEN RECORDING” până la sfârșit (antetul e doar pentru noi).
„Sign-in required” = NU (aplicația merge fără cont). NU trimite la recenzie.
"""
import os
import sys

from testflight_distribuie import BUNDLE, cere

FISIER = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'store', 'REVIEW_NOTES_2.1.md')


def main():
    ver = sys.argv[1].strip() if len(sys.argv) > 1 and sys.argv[1].strip() else '1.0'
    txt = open(FISIER, encoding='utf-8').read()
    i = txt.find('1. SCREEN RECORDING')
    if i < 0:
        sys.exit('nu găsesc „1. SCREEN RECORDING” în ' + FISIER)
    note = txt[i:].strip()
    if len(note) > 4000:
        sys.exit(f'notele au {len(note)} caractere (maxim 4000)')

    _, d = cere('GET', f'/apps?filter[bundleId]={BUNDLE}')
    app = next(a['id'] for a in d['data'] if a['attributes'].get('bundleId') == BUNDLE)
    _, d = cere('GET', f'/apps/{app}/appStoreVersions?filter[platform]=IOS&filter[versionString]={ver}&limit=1')
    if not d.get('data'):
        sys.exit(f'nu există versiunea iOS {ver}')
    vid = d['data'][0]['id']

    _, d = cere('GET', f'/appStoreVersions/{vid}/appStoreReviewDetail')
    det = d.get('data')
    attrs = {'notes': note, 'demoAccountRequired': False}
    if det:
        cod, r = cere('PATCH', f"/appStoreReviewDetails/{det['id']}",
                      {'data': {'type': 'appStoreReviewDetails', 'id': det['id'], 'attributes': attrs}})
    else:
        cod, r = cere('POST', '/appStoreReviewDetails',
                      {'data': {'type': 'appStoreReviewDetails', 'attributes': attrs,
                                'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}})
    print(f'note recenzie ({len(note)} caractere):', cod, r.get('eroare', ''), flush=True)
    if cod not in (200, 201):
        sys.exit('scrierea notelor a eșuat')
    _, d = cere('GET', f'/appStoreVersions/{vid}/appStoreReviewDetail')
    a = (d.get('data') or {}).get('attributes') or {}
    ok = (a.get('notes') or '').strip() == note and a.get('demoAccountRequired') is False
    print('verificat: notele sunt cele din fișier, sign-in required = nu' if ok else 'ATENȚIE: notele citite înapoi diferă')
    if not ok:
        sys.exit(1)


if __name__ == '__main__':
    main()
