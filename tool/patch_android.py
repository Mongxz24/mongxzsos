"""Menyiapkan folder android hasil `flutter create` untuk Firebase + izin media."""
import os
import re
import sys

ROOT = 'android'
PERMS = '''
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.RECORD_AUDIO"/>
    <uses-permission android:name="android.permission.CAMERA"/>
'''
GMS_VERSION = '4.4.2'


def read(p):
    with open(p, encoding='utf-8') as f:
        return f.read()


def write(p, s):
    with open(p, 'w', encoding='utf-8') as f:
        f.write(s)


def patch_settings():
    for name in ('settings.gradle.kts', 'settings.gradle'):
        p = os.path.join(ROOT, name)
        if not os.path.exists(p):
            continue
        s = read(p)
        if 'com.google.gms.google-services' in s:
            return True
        if name.endswith('.kts'):
            line = '    id("com.google.gms.google-services") version "%s" apply false\n' % GMS_VERSION
            s2 = re.sub(r'(\s*id\("org\.jetbrains\.kotlin\.android"\)[^\n]*\n)', lambda m: m.group(1) + line, s, count=1)
        else:
            line = '    id "com.google.gms.google-services" version "%s" apply false\n' % GMS_VERSION
            s2 = re.sub(r'(\s*id "org\.jetbrains\.kotlin\.android"[^\n]*\n)', lambda m: m.group(1) + line, s, count=1)
        write(p, s2)
        return 'com.google.gms.google-services' in s2
    return False


def patch_app_gradle():
    for name in ('build.gradle.kts', 'build.gradle'):
        p = os.path.join(ROOT, 'app', name)
        if not os.path.exists(p):
            continue
        s = read(p)
        if name.endswith('.kts'):
            if 'com.google.gms.google-services' not in s:
                s = re.sub(r'(\s*id\("com\.android\.application"\)[^\n]*\n)',
                           lambda m: m.group(1) + '    id("com.google.gms.google-services")\n', s, count=1)
            s = re.sub(r'minSdk\s*=\s*[^\n]+', 'minSdk = 23', s, count=1)
        else:
            if 'com.google.gms.google-services' not in s:
                s = re.sub(r'(\s*id "com\.android\.application"[^\n]*\n)',
                           lambda m: m.group(1) + '    id "com.google.gms.google-services"\n', s, count=1)
            s = re.sub(r'minSdkVersion\s+[^\n]+', 'minSdkVersion 23', s, count=1)
        write(p, s)
        return 'com.google.gms.google-services' in s and re.search(r'minSdk(Version)?\s*=?\s*23', s) is not None
    return False


def patch_manifest():
    p = os.path.join(ROOT, 'app', 'src', 'main', 'AndroidManifest.xml')
    s = read(p)
    if 'android.permission.RECORD_AUDIO' not in s:
        s = re.sub(r'(<manifest[^>]*>)', lambda m: m.group(1) + PERMS, s, count=1)
        write(p, s)
    return 'android.permission.RECORD_AUDIO' in s


results = {
    'settings.gradle': patch_settings(),
    'app/build.gradle': patch_app_gradle(),
    'AndroidManifest.xml': patch_manifest(),
}
for k, v in results.items():
    print(('OK   ' if v else 'GAGAL'), k)
if not all(results.values()):
    sys.exit('Ada file yang gagal di-patch, kirim isi file android/*.gradle* ke Claude.')
