#!/usr/bin/env python3
"""Create isolated harmless .desktop entries for actual QML DesktopEntries discovery."""
import pathlib,sys,os
root=pathlib.Path(sys.argv[1]); data=root/'home/.local/share'; apps=data/'applications'; icons=data/'icons'; apps.mkdir(parents=True,exist_ok=True);icons.mkdir(parents=True,exist_ok=True)
log=root/'launcher-fixture.log'; runner=root/'fixture-launcher.sh';runner.write_text('#!/bin/sh\nprintf "%s\\n" "$1" >> "'+str(log)+'"\n');runner.chmod(0o700)
entries=[('terminal','Kitty','Terminal emulator','terminal','#4f8e9f'),('files','Dolphin','File manager','folder','#508aca'),('browser','Firefox','Web browser','browser','#c97844'),('editor','Kate','Text editor','editor','#7b9f73'),('settings','System Settings','Configure desktop','settings','#7087bc'),('preview','Tide Preview Test','Safe isolated launcher fixture','terminal','#6f87be')]
# These icons belong to synthetic fixtures, not user apps. Actual LauncherView still renders them.
paths={'terminal':'<path d="M7 10l5 6-5 6 M16 22h10" fill="none" stroke="white" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"/>','folder':'<path d="M5 10h10l3 3h11v14H5z" fill="white" opacity=".9"/>','browser':'<circle cx="17" cy="17" r="10" fill="none" stroke="white" stroke-width="2"/><path d="M7 17h20M17 7c-8 10-8 10 0 20M17 7c8 10 8 10 0 20" fill="none" stroke="white" stroke-width="1.5"/>','editor':'<rect x="9" y="6" width="16" height="22" rx="2" fill="white" opacity=".9"/><path d="M12 12h10M12 17h10M12 22h8" stroke="#354757" stroke-width="2"/>','settings':'<circle cx="17" cy="17" r="8" fill="none" stroke="white" stroke-width="3"/><circle cx="17" cy="17" r="3" fill="white"/>'}
for app,name,comment,symbol,color in entries:
    ico=icons/f'tide-preview-{app}.svg';ico.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 34 34"><rect x="1" y="1" width="32" height="32" fill="{color}" rx="8"/>{paths[symbol]}</svg>')
    (apps/f'tide-preview-{app}.desktop').write_text(f'[Desktop Entry]\nType=Application\nVersion=1.0\nName={name}\nComment=Tide lab · {comment}\nKeywords=tide;lab;\nExec={runner} {app}\nIcon={ico}\nTerminal=false\nCategories=Utility;\n')
