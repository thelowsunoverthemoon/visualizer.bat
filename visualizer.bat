<!-- : Begin batch script
@ECHO OFF
IF "%~n0" == "pane" (
    GOTO :%1
)

SETLOCAL DISABLEDELAYEDEXPANSION
CALL :PRELUDE
CALL :SET_OPTIONS

:NEXT_ARGUMENT
SET "argument=%~1"
SHIFT /1
IF defined argument (
    CALL :READ_ARGUMENT
    IF ERRORLEVEL 1 (
        GOTO :HELP
    )

    GOTO :NEXT_ARGUMENT
)

IF not defined song (
    GOTO :HELP
)
IF not defined sound (
    SET "sound=%song%"
)
IF defined chosen (
    SET "layout=%chosen%"
)
IF not exist "%sound%" (
    ECHO Can't find "%sound%"
    EXIT /B 1
)

CALL :SET_FOLDER
SETLOCAL ENABLEDELAYEDEXPANSION

IF not exist info.txt (
    ECHO Reading the notes, this is only needed once for every song
    CALL :READ_SONG
    IF ERRORLEVEL 1 (
        EXIT /B 1
    )
)

CALL :MAKE_LAYOUT
CALL :OPEN_PANES
CALL :WAIT_FOR start.txt
EXIT /B 0

:HELP
ECHO(
ECHO visualizer song.mid [/SOUND file] [/VOLUME 0-100] [/SIZE columnsxrows] [/DELAY hundredths] [layout]
ECHO(
ECHO   /SOUND    play this file instead of the MIDI file, for example the song it was made from
ECHO   /DELAY    show everything later (or earlier with a minus), in hundredths of a second
ECHO(
ECHO The layout is a list of panes. /C starts a new column, /R starts a new row in that column, and panes
ECHO in the same row are next to each other. Add :number for the size in percent:
ECHO(
ECHO   visualizer song.mid /C:40 city /C /R:30 scope iso:30 /R roll
ECHO(
ECHO Panes: %panes%
EXIT /B 1

:PANE <name> <id> <last> <volume> <delay>
SETLOCAL DISABLEDELAYEDEXPANSION
CALL :PRELUDE
SET "name=%2"
SET "id=%3"
SET "last=%4"
SET "volume=%5"
SET "delay=%6"

CALL :OPEN_THREADS
CALL :CLEAR_VARIABLES name id
CALL :MACROS
SETLOCAL ENABLEDELAYEDEXPANSION
CALL :SET_PANE

:NEXT_SIZE
DEL size.%id% 2>NUL
CALL :GET_SIZE
>measured.%id% ECHO !tall! !wide!
CALL :SET_%name%

:NEXT_SONG
IF exist size.%id% (
    GOTO :NEXT_SIZE
)

>set.%id% ECHO(
CALL :WAIT_FOR start.txt
CALL :GET_START
IF !now! GTR %limit% (
    PATHPING 127.0.0.1 -n -q 1 -p 50 >NUL
    GOTO :NEXT_SONG
)

3<notes.txt (
    FOR /L %%# in (1, 1, 2000) DO %$notes% (
        SET "line="
    )

    <NUL SET /P "=%\e%[0m%\e%[2J%\e%[1;2H%gray%%name%"
    CALL :%name%
)

GOTO :NEXT_SONG

:SET_CITY
SET /A "ground=tall * 3 / 4"
IF %ground% LSS 4 (
    SET "ground=4"
)
SET /A "waterTop=ground + 2, middle=wide / 2, sunSize=ground / 3 * 2 - 1"
FOR %%M in (14 %middle%) DO (
    IF !sunSize! GTR %%M (
        SET "sunSize=%%M"
    )
)
IF %sunSize% LSS 1 (
    SET "sunSize=1"
)
SET "water=?_oo_???/GC??CGGG/?@@@???@"

CALL :MAKE_RAIN
CALL :MAKE_SUN
CALL :MAKE_SUN_COLOURS
CALL :SET_TINTS
GOTO :EOF

:CITY
<NUL SET /P "=%\e%P1;91;1;8;0;2;16;0{ @!rain.0!%\e%\%\e%P1;94;1;8;0;2;16;0{ @!water!%\e%\%\e%]4!sun.0!%\e%\"
CALL :DRAW_RAIN
<NUL SET /P "=!sun!"
CALL :DRAW_TOWERS

SET "pulse=7"
SET "fix="

FOR /L %%# in (1, 1, %frames%) DO IF defined playing (
    %$clock%
    SET /A "fall=frame & 7"
    SET "screen=!fix!"
    SET "fix="

    %$notes% (
        IF "%%A" == "%beat%" (
            SET "pulse=0"
        )
        IF "%%A" == "s" (
            FOR /L %%# in (1, 1, 3) DO (
                SET /A "y=!RANDOM! %% (ground - 3) + 3, push=!RANDOM! %% 2 + 1"
                SET "screen=!screen!%\e%[!y!;1H%\e%[!push!@"
                SET "fix=%\e%[!y!;1H%\e%[!push!P!fix!"
            )
        )

        IF not defined drum.%%A (
            SET /A "building=(%%B - low) * towers / keys + 32"
            SET "hit.!building!=0"
        )
    )

    IF !pulse! LSS 8 (
        FOR %%P in (!pulse!) DO (
            SET "palette=!palette!!sun.%%P!"
        )
        SET /A "pulse+=1"
    )

    FOR /L %%I in (32, 1, !last!) DO IF defined hit.%%I (
        FOR /F "tokens=1,2" %%T in ("!tint.%%I! !hit.%%I!") DO (
            SET "palette=!palette!;%%I;!%%T.%%U!"
        )
        SET /A "hit.%%I+=1"
        IF "!hit.%%I!" == "20" (
            SET "hit.%%I="
        )
    )

    IF "!fall!" == "0" (
        SET "water=!water:~1,7!!water:~0,1!/!water:~10,7!!water:~9,1!/!water:~19,7!!water:~18,1!"
        SET "screen=!screen!%\e%P1;94;1;8;0;2;16;0{ @!water!%\e%\"
    )
    FOR %%F in (!fall!) DO (
        SET "screen=!screen!%\e%P1;91;1;8;0;2;16;0{ @!rain.%%F!%\e%\"
    )

    %$show%
)
GOTO :EOF

:MAKE_RAIN
SET "sixel=?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
SET "empty=???????"
SET "column.0=2"
SET "column.1=5"
SET "column.2=7"

FOR /L %%F in (0, 1, 7) DO (
    SET "rain.%%F="
    FOR /L %%G in (0, 1, 2) DO (
        SET /A "y=(%%F * 2 + %%G * 5) %% 16, drop=(31 << y | 31 << y >> 16) & 65535"
        FOR /L %%B in (0, 6, 12) DO (
            SET /A "value=drop >> %%B & 63"
            FOR /F "tokens=1,2" %%V in ("!value! !column.%%G!") DO (
                SET "rain.%%F=!rain.%%F!!empty:~0,%%W!!sixel:~%%V,1!/"
            )
        )
        SET "rain.%%F=!rain.%%F:~0,-1!;"
    )
    SET "rain.%%F=!rain.%%F:~0,-1!"
)
GOTO :EOF

:MAKE_SUN_COLOURS
FOR /L %%F in (0, 1, 7) DO (
    SET "sun.%%F="
    SET "index=8"
    FOR %%C in ("255 220 90" "255 195 80" "255 170 75" "255 145 75" "255 120 80" "255 95 90" "250 75 105" "240 60 120" "225 45 135" "205 35 145" "185 25 155") DO (
        FOR /F "tokens=1-3" %%R in (%%C) DO (
            SET /A "bright=100 - %%F * 6, red=%%R * bright / 100 * 2, green=%%S * bright / 100 * 2, blue=%%T * bright / 100 * 2"
            FOR /F "tokens=1-3" %%X in ("!red! !green! !blue!") DO (
                SET "sun.%%F=!sun.%%F!;!index!;#!hex:~%%X,2!!hex:~%%Y,2!!hex:~%%Z,2!"
            )
            SET /A "index+=1"
        )
    )
)
GOTO :EOF

:MAKE_SUN
SETLOCAL
SET "letters=&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz"
SET "letter=0"
SET "font="
SET "sun="

SET /A "height=sunSize * 16, round=height / 2, half=(round * 23 / 24 + 7) / 8, columns=half * 8 - 1, half-=1, bottom=sunSize - 1, root=height"

FOR /L %%D in (0, 1, %columns%) DO (
    SET /A "square=height * height - (%%D * 2 + 1) * (%%D * 2 + 1) * 1089 / 1000"
    IF !square! GTR 0 (
        SET /A "root=(root + square / root) / 2, root=(root + square / root) / 2, root=(root + square / root) / 2, root=(root + square / root) / 2"
    ) else (
        SET "root=0"
    )
    SET /A "edge.%%D=round - (root + 1) / 2"
)

FOR /L %%Y in (0, 1, %bottom%) DO (
    SET "stripe.%%Y=65535"
)
IF %sunSize% GTR 6 (
    FOR /L %%S in (0, 1, 3) DO (
        SET /A "from=round + round * (%%S * 27 + 2) / 100, to=from + round * (%%S * 25 + 32) / 1000 - 1"
        FOR /L %%P in (!from!, 1, !to!) DO (
            SET /A "y=%%P / 16"
            SET /A "stripe.!y!&=~(1 << (%%P & 15))"
        )
    )
)

FOR /L %%Y in (0, 1, %bottom%) DO (
    CALL :MAKE_SUN_LINE %%Y
)

FOR /F "delims=" %%S in ("%\e%P1;6;1;8;0;2;16;0{ @!font:~1!%\e%\%\e%( @!sun!%\e%(B%\e%[m") DO (
    ENDLOCAL
    SET "sun=%%S"
)
GOTO :EOF

:MAKE_SUN_LINE <row>
SET /A "first=%1 * 16, end=first + 16, stripe=stripe.%1, colour=8 + %1 * 11 / sunSize, x=middle + 1, y=%1 + 3"
SET "left="
SET "right="

FOR /L %%X in (0, 1, %half%) DO (
    SET /A "in=%%X * 8, out=in + 7"
    SET /A "near=edge.!in!, far=edge.!out!, empty=(end - near - 1 | height - near - first - 1) >> 31, cut=(first - far | height - far - end) >> 31"
    IF "!empty!" == "0" (
        SET "pair="
        IF "!cut!" == "0" (
            SET "pair=!solid.%stripe%!"
        )
        IF not defined pair (
            CALL :MAKE_SUN_PAIR
        )
        IF "!cut!" == "0" (
            SET "solid.%stripe%=!pair!"
        )

        SET "left=!pair:~0,1!!left!"
        SET "right=!right!!pair:~1!"
        SET /A "x-=1"
    )
)

SET "sun=!sun!%\e%[%y%;!x!H%\e%[38;5;%colour%m!left!!right!"
GOTO :EOF

:MAKE_SUN_PAIR
SET "a="
SET "b="
SET "c="

FOR /L %%D in (%in%, 1, %out%) DO (
    SET /A "up=edge.%%D - first, up&=~(up >> 31), up-=(up - 16) & ~(up - 16 >> 31)"
    SET /A "down=edge.%%D + end - height, down&=~(down >> 31), down-=(down - 16) & ~(down - 16 >> 31)"
    SET /A "dots=stripe & 65535 << up & 65535 >> down, one=dots & 63, two=dots >> 6 & 63, three=dots >> 12"
    FOR /F "tokens=1-3" %%A in ("!one! !two! !three!") DO (
        SET "a=!sixel:~%%A,1!!a!!sixel:~%%A,1!"
        SET "b=!sixel:~%%B,1!!b!!sixel:~%%B,1!"
        SET "c=!sixel:~%%C,1!!c!!sixel:~%%C,1!"
    )
)

SET "font=!font!;!a:~0,8!/!b:~0,8!/!c:~0,8!;!a:~8!/!b:~8!/!c:~8!"
SET "pair=!letters:~%letter%,2!"
SET /A "letter+=2"
GOTO :EOF

:DRAW_RAIN
SET /A "drops=wide / 16"
SET "kinds={|}"
FOR /L %%Y in (2, 1, %ground%) DO (
    SET "line="
    FOR /L %%# in (1, 1, %drops%) DO (
        SET /A "x=!RANDOM! %% (wide - 2) + 2, kind=!RANDOM! %% 3"
        FOR %%K in (!kind!) DO (
            SET "line=!line!%\e%[%%Y;!x!H!kinds:~%%K,1!"
        )
    )

    <NUL SET /P "=%\e%[38;2;40;75;120m%\e%( @!line!%\e%(B"
)
GOTO :EOF

:DRAW_TOWERS
SET "corners=│▀"
SET "windows=▪▪ ▪ ▪▪▪ ▪▪  ▪▪ ▪ ▪▪▪  ▪ ▪▪ ▪ "
SET "waves=~~~~~"
SET "edges="
SET /A "x=2, index=32, kind=!RANDOM! %% 5"

FOR /L %%# in (1, 1, %wide%) DO (
    SET /A "long=!RANDOM! %% 3 + 3, end=x + long"
    IF !end! LSS %wide% (
        CALL :DRAW_TOWER !index!
        SET /A "x=end + !RANDOM! %% 3 + 1, index+=1, kind=(kind + !RANDOM! %% 4 + 1) %% 5"
    )
)
SET /A "last=index - 1, towers=index - 32"

SET "line="
FOR /L %%I in (33, 1, %last%) DO (
    CALL :ADD_BRIDGES %%I
)
<NUL SET /P "=!line!"

SET "screen=%\e%[38;2;8;10;22m"
FOR %%E in (%edges%) DO (
    FOR /F "tokens=1-3 delims=." %%A in ("%%E") DO (
        IF %%B GTR 1 (
            SET /A "far=(%%A * 2 - 1 - middle * 2) * 4, up=(%%B * 2 - 5 - sunSize) * 8, inside=far * far * 1089 / 1000 + up * up - (sunSize * 8 - 4) * (sunSize * 8 - 4) >> 31"
            SET "behind=49"
            IF "!inside!" == "-1" (
                SET /A "colour=8 + (%%B - 3) * 11 / sunSize"
                SET "behind=48;5;!colour!"
            )
            SET "screen=!screen!%\e%[%%B;%%AH%\e%[!behind!m!corners:~%%C,1!"
            %$part%
        )
    )
)
<NUL SET /P "=!screen!%\e%[m"
GOTO :EOF

:DRAW_TOWER <index>
SET /A "odd=%1 & 1, roof=ground - ground / 3 - !RANDOM! %% (ground / 6 + 1) - odd * ground / 6, right=end - 1, center=x + long / 2"
SET "tint.%1=cyan"
IF "%odd%" == "1" (
    SET "tint.%1=pink"
)
SET "hit.%1=15"

SET "rows="
FOR /L %%Y in (%roof%, 1, %ground%) DO (
    SET "rows=!rows! %%Y.%x%.%long%"
)
CALL :ROOF_%kind%

SET "line=%\e%[48;2;8;10;22m%\e%[38;5;%1m"
FOR %%R in (%rows%) DO (
    FOR /F "tokens=1-3 delims=." %%A in ("%%R") DO (
        SET /A "from=!RANDOM! %% 24"
        IF %%A GTR 1 (
            FOR %%F in (!from!) DO (
                SET "line=!line!%\e%[%%A;%%BH!windows:~%%F,%%C!"
            )
        )
    )
)

SET "line=!line!%\e%[49m%\e%( @"
FOR /L %%Y in (%waterTop%, 1, %tall%) DO (
    SET "line=!line!%\e%[%%Y;%x%H!waves:~0,%long%!"
)
<NUL SET /P "=!line!%\e%(B"

SET /A "x.%1=x, end.%1=end, roof.%1=roof, top.%1=top"
GOTO :EOF

:ROOF_0
SET /A "top=roof - long"
FOR /L %%I in (1, 1, %long%) DO (
    SET /A "y=roof - %%I, size=long - %%I, corner=x + size"
    SET "edges=!edges! !corner!.!y!.0"
    IF !size! GTR 0 (
        SET "rows=!rows! !y!.%x%.!size!"
    )
)
GOTO :EOF

:ROOF_1
SET /A "top=roof - long"
FOR /L %%I in (1, 1, %long%) DO (
    SET /A "y=roof - %%I, size=long - %%I, corner=x + %%I - 1, cell=corner + 1"
    SET "edges=!edges! !corner!.!y!.1"
    IF !size! GTR 0 (
        SET "rows=!rows! !y!.!cell!.!size!"
    )
)
GOTO :EOF

:ROOF_2
SET /A "deep=long / 2, top=roof - deep"
FOR /L %%I in (1, 1, %deep%) DO (
    SET /A "y=roof - %%I, size=deep - %%I, near=x + size, far=right - size, cell=far + 1"
    SET "edges=!edges! !near!.!y!.0 !far!.!y!.1"
    IF !size! GTR 0 (
        SET "rows=!rows! !y!.%x%.!size! !y!.!cell!.!size!"
    )
)
GOTO :EOF

:ROOF_3
SET /A "top=roof - 4, cell=x + 1, size=long - 2, first=roof - 1, second=roof - 2, third=roof - 3"
SET "rows=!rows! %first%.%cell%.%size% %second%.%cell%.%size%"
SET "edges=!edges! %center%.%third%.4 %center%.%top%.4"
GOTO :EOF

:ROOF_4
SET /A "top=roof - 2, cell=x + 1, size=long - 2, first=roof - 1"
SET "rows=!rows! %first%.%cell%.%size%"
SET "edges=!edges! %x%.%first%.1 %right%.%first%.0 %center%.%top%.4"
GOTO :EOF

:ADD_BRIDGES <index>
SET /A "old=%1 - 1, older=%1 - 2, high=roof.%1"
IF !roof.%old%! GTR %high% (
    SET "high=!roof.%old%!"
)
SET /A "from=end.%old%, to=x.%1 - 1, size=to - from + 1, y=high + 1 + !RANDOM! %% ((ground - high) / 2 + 1), under=y + 1, cell=!RANDOM! %% 24"
IF %under% LSS %ground% (
    SET "line=!line!%\e%[48;2;8;10;22m%\e%[38;5;%old%m%\e%[%y%;%from%H!windows:~%cell%,%size%!"
    IF %size% GTR 1 (
        SET "edges=!edges! %from%.%under%.2 %to%.%under%.3"
    )
)

IF not defined roof.%older% (
    GOTO :EOF
)
SET /A "high=roof.%1"
IF !roof.%older%! GTR %high% (
    SET "high=!roof.%older%!"
)
SET /A "y=high + 1, from=end.%older%, to=x.%1 - 1"
IF %y% LSS !top.%old%! (
    FOR /L %%X in (%from%, 1, %to%) DO (
        SET "edges=!edges! %%X.%y%.5"
    )
)
GOTO :EOF

:SET_ROLL
CALL :SET_TINTS
SET /A "right=wide - 1, head=6 + (right - 6) / 4, ahead=right - head, rows=tall - 6, halves=rows * 2, span=keys"
IF %span% LSS %halves% (
    SET "span=%halves%"
)

SET "labels="
FOR /L %%K in (%low%, 1, %high%) DO (
    SET /A "spot.%%K=(high - %%K) * halves / span, y=spot.%%K / 2 + 3, tone=%%K %% 12, octave=%%K / 12 - 1"
    IF "!tone!" == "0" (
        SET "labels=!labels!%\e%[!y!;2H%gray%c!octave!"
    )
)

SET "y=%tall%"
SET "rails=%\e%[38;5;236m"
FOR %%D in (o.hh.c s.sn.b x.kd.a) DO (
    FOR /F "tokens=1-3 delims=." %%A in ("%%D") DO (
        SET "drum.%%A=%\e%[!y!;%right%H"
        SET "shape.%%A=%%C"
        SET "labels=!labels!%\e%[!y!;2H%gray%%%B"
        SET "rails=!rails!%\e%[!y!;%right%H─"
        SET /A "y-=1"
    )
)

SET "barLine=%\e%[38;5;237m"
SET /A "bottom=tall - 4, labelAt=right - 2"
FOR /L %%Y in (3, 1, %tall%) DO (
    IF not "%%Y" == "%bottom%" (
        SET "barLine=!barLine!%\e%[%%Y;%right%H┊"
    )
)

SET "pipe.0="
SET "pipe.1="
FOR /L %%# in (3, 1, %rows%) DO (
    SET "pipe.0=!pipe.0!%\e%[D%\e%[BU"
    SET "pipe.1=!pipe.1!%\e%[D%\e%[AU"
)

SET "dim.cyan=210"
SET "dim.pink=211"
SET "colours=210;!cyan.13!;211;!pink.13!"
FOR %%C in (cyan pink gold) DO (
    SET "soon.%%C=!%%C.14!"
    SET "levels.%%C="
    FOR %%I in (0 1 2 3 5 7 9) DO (
        SET "levels.%%C=!levels.%%C!!%%C.%%I! "
    )
    FOR /L %%I in (0, 1, 19) DO (
        SET "%%C.%%I="
    )
)

SET "hollow=ABCDEFGH"
SET "filled=IJKLMNOP"
SET "thin=QR"
SET "thicks=STSTSTST"
SET "corners=VWXY"
<NUL SET /P "=%\e%P1;33;1;8;0;2;16;0{ @{~~BB~~{/?BBBBBB;/o{{KK{{o/BNNKKNNB;{~~BB~~{/?BBBBBB;???~~/o{{NN{{o/BNNKKNNB;{~~BB~~{/?BB~~BB/???NN;/o{{KK{{o/BNNKKNNB;{~~BB~~{/_bb~~BB/@@@@@;WWWww/o{{NN{{o/BNNKKNNB;{~~~~~~{/?BBBBBB;/o{{{{{{o/BNNNNNNB;{~~~~~~{/?BBBBBB;???~~/o{{~~{{o/BNNNNNNB;{~~~~~~{/?BB~~BB/???NN;/o{{{{{{o/BNNNNNNB;{~~~~~~{/_bb~~BB/@@@@@;WWWww/o{{~~{{o/BNNNNNNB;WWWWWWWW;/________/@@@@@@@@;{{{{{{{{;/oooooooo/BBBBBBBB;???~~/???~~/???NN;WWWww/???~~/???NN;WWW^^;/_____/@@@NN;???~~/___~~/@@@@@%\e%\%\e%P1;65;1;8;0;2;16;0{ @_oooooo_/^~~~~~~^;??_oo_/EN^~~^NE;/??NNNN%\e%\"
GOTO :EOF

:ROLL
<NUL SET /P "=%\e%[1;%head%H%\e%[97m▼!labels!%\e%]4;%colours%%\e%\%\e%[2;%tall%r%\e%( @"

SET /A "shown=now / 6 - ahead - 1, wasBar=0, label=0"
FOR /F "delims==" %%V in ('2^>NUL SET at. ^& 2^>NUL SET fill. ^& 2^>NUL SET fade. ^& 2^>NUL SET ends. ^& 2^>NUL SET path. ^& 2^>NUL SET trace. ^& 2^>NUL SET was.') DO (
    SET "%%V="
)
SET "open="
SET "glow="

FOR /L %%# in (1, 1, %frames%) DO IF defined playing (
    %$clock%
    SET /A "column=now / 6, from=shown + 1, part=frame & 1"
    SET "screen="

    FOR /L %%S in (!from!, 1, !column!) DO (
        SET /A "now=(%%S + ahead) * 6 + 5, shown=%%S"
        SET "marks="
        IF not "!bar!" == "!wasBar!" (
            IF !next! LEQ !now! (
                SET "wasBar=!bar!"
                SET "marks=%barLine%"
                SET "label=4"
            )
        )

        IF !label! GTR 0 (
            SET /A "label-=1"
            IF "!label!" == "0" (
                SET "marks=!marks!%\e%[2;%labelAt%H%gray%%\e%(B!wasBar!%\e%( @"
            )
        )

        FOR %%O in (!ends.%%S!) DO IF defined open (
            SET "open=!open:%%~O=!"
        )
        SET "ends.%%S="
        SET "screen=!screen!%\e%[2;7H%\e%['~%rails%!marks!!trace.h!!trace.l!!open!"

        %$notes% (
            SET /A "wait=next / 6, long=(%%D + 3) / 6 - 1, end=%%S + long + 1"
            FOR /F "tokens=1-3" %%T in ("!tint.%%A! !wait! !end!") DO (
                IF not "!was.%%T!" == "%%U" (
                    SET "was.%%T=%%U"
                    SET /A "slot.%%T=slot.%%T + 1 & 63, ink.%%T=slot.%%T + first.%%T"
                    SET "fade.!ink.%%T!=!levels.%%T!"
                    SET "at.%%U=!at.%%U! !ink.%%T! "
                    SET "palette=!palette!;!ink.%%T!;!soon.%%T!"
                )

                IF defined drum.%%A (
                    SET "screen=!screen!!drum.%%A!%\e%[38;5;!ink.%%T!m!shape.%%A!"
                ) else (
                    SET /A "spot=spot.%%B, y=spot / 2 + 3, node=spot & 1"
                    IF not "!was.%%A! !path.%%A!" == "%%U !spot!" (
                        IF not "!was.%%A!" == "%%U" (
                            IF defined path.%%A (
                                SET /A "old=path.%%A, gap=spot / 2 - old / 2, up=gap >> 31 & 1, length=(gap * (1 - up * 2) - 1) * 7, corner=(old & 1) * 2 + up, old=old / 2 + 3"
                                IF not "!gap!" == "0" (
                                    SET /A "node+=2 + up * 2"
                                    FOR /F "tokens=1-3" %%E in ("!up! !corner! !length!") DO (
                                        SET "screen=!screen!%\e%[!old!;%right%H%\e%[38;5;!dim.%%T!m!corners:~%%F,1!!pipe.%%E:~0,%%G!"
                                    )
                                ) else IF not "!path.%%A!" == "!spot!" (
                                    SET /A "node+=6"
                                )
                            )
                            SET "was.%%A=%%U"
                            SET "path.%%A=!spot!"
                            SET /A "half=spot & 1"
                            FOR %%E in (!half!) DO (
                                SET "trace.%%A=%\e%[!y!;%right%H%\e%[38;5;!dim.%%T!m!thin:~%%E,1!"
                            )
                        )

                        FOR %%E in (!node!) DO (
                            SET "screen=!screen!%\e%[!y!;%right%H%\e%[38;5;!ink.%%T!m!hollow:~%%E,1!"
                            SET "fill.%%U=!fill.%%U!%\e%[!y!;%head%H%\e%[38;5;!ink.%%T!m!filled:~%%E,1!"
                            IF !long! GTR 0 (
                                SET "thick=%\e%[!y!;%right%H%\e%[38;5;!ink.%%T!m!thicks:~%%E,1!"
                                SET "open=!open!!thick!"
                                SET "ends.%%V=!ends.%%V! "!thick!""
                            )
                        )
                    )
                )
            )
        )

        IF defined at.%%S (
            SET "screen=!screen!!fill.%%S!"
            SET "glow=!glow!!at.%%S!"
            SET "at.%%S="
            SET "fill.%%S="
            SET "part=0"
        )
        %$part%
    )

    IF "!part!" == "0" (
        FOR %%G in (!glow!) DO (
            FOR /F "tokens=1*" %%A in ("!fade.%%G!") DO (
                SET "palette=!palette!;%%G;%%A"
                SET "fade.%%G=%%B"
                IF "%%B" == "" (
                    SET "glow=!glow: %%G =!"
                )
            )
        )
    )

    %$show%
)
<NUL SET /P "=%\e%(B%\e%[r"
GOTO :EOF

:SET_CYCLE
CALL :SET_TINTS
SET /A "rows=(tall - 2) / 2, widest=(wide - 3) / 4, center=tall / 2 + 1, middle=(wide + 1) / 2"
IF %rows% GTR %widest% (
    SET "rows=%widest%"
)

SET "file=..\cycle.%wide%x%tall%.txt"
IF not exist "%file%" (
    CALL :MAKE_PLATES
)

SET "index=16"
FOR %%C in ("cyan #406a75" "gold #756840" "pink #75405f") DO (
    FOR /F "tokens=1,2" %%A in (%%C) DO (
        SET "first.%%A=!index!"
        FOR /L %%# in (1, 1, 16) DO (
            SET "dark.!index!=!%%A.13!"
            SET "mark.!index!=%%B"
            SET /A "index+=1"
        )
    )
)
FOR %%L in (h l x s o) DO (
    SET "fade.%%L="
    FOR %%C in (!tint.%%L!) DO (
        FOR /L %%I in (0, 1, 13) DO (
            SET "fade.%%L=!fade.%%L!!%%C.%%I! "
        )
    )
)

SET /A "left=middle - 3, above=center - 1, below=center + 1, x=middle - 1"
SET "plate="
SET "bars="
SET "ink=%\e%[%center%;%x%H%\e%[97m"
IF %rows% GTR 5 (
    SET "plate=%\e%( @%\e%[%above%;%left%H%\e%[38;5;65m)))))%\e%[%center%;%left%H%\e%[38;5;64m'%\e%[48;5;64m     %\e%[49m(%\e%(B"
    SET "ink=%\e%[%center%;%x%H%\e%[48;5;64;38;5;66m"
    SET "bars=*******"
)
SET "flash=#99edff #7edcf0 #5fcbe0 #41bad1 #22a9c1 #03a0c2"
GOTO :EOF

:CYCLE
SETLOCAL
FOR /F "usebackq delims=" %%C in ("%file%") DO (
    <NUL SET /P "=%%C"
)
FOR /L %%S in (16, 1, 63) DO (
    SET "glow.%%S="
    SET "palette=!palette!;%%S;!dark.%%S!"
)
<NUL SET /P "=%\e%]4;64;#03a0c2;65;#075b6d;66;#060a10%\e%\%plate%"
SET "glow.64="
SET "shown="
SET /A "old=16, full=-1, from=0, last=0"
FOR %%V in (hex spaces directions names plate file rows widest above) DO (
    SET "%%V="
)
FOR %%C in (cyan pink gold) DO (
    FOR /L %%I in (0, 1, 19) DO (
        SET "%%C.%%I="
    )
)

FOR /L %%# in (1, 1, %frames%) DO IF defined playing (
    %$clock%
    SET "screen="

    %$notes% (
        SET /A "spot=first.!tint.%%A! + place, from=place, last=next"
        SET "glow.!spot!=!fade.%%A!"
        IF "%%A" == "%beat%" (
            SET "glow.64=%flash%"
        )
    )

    IF not "!shown!" == "!bar!" (
        SET "shown=!bar!"
        SET "digits=00!bar!"
        SET "screen=%ink%!digits:~-3!%\e%[0m"
    )

    SET /A "part=16 + frame %% 3, step=16 + (from + (place - from & 15) * (now - last) / (next - last | 1) & 15)"
    IF not "!step!" == "!old!" (
        FOR /L %%S in (!old!, 16, 63) DO IF not defined glow.%%S (
            SET "palette=!palette!;%%S;!dark.%%S!"
        )
        FOR /L %%S in (!step!, 16, 63) DO IF not defined glow.%%S (
            SET "palette=!palette!;%%S;!mark.%%S!"
        )
        SET /A "old=step, fill=(step - 16) * 7 / 16 + 1"
        IF defined bars IF not "!fill!" == "!full!" (
            SET "full=!fill!"
            FOR %%P in (!fill!) DO (
                SET "screen=!screen!%\e%( @%\e%[%below%;%left%H%\e%[38;5;64m!bars:~0,%%P!%\e%[38;5;65m!bars:~%%P!%\e%(B"
            )
        )
    )

    FOR /L %%S in (!part!, 3, 64) DO IF defined glow.%%S (
        FOR /F "tokens=1*" %%A in ("!glow.%%S!") DO (
            SET "palette=!palette!;%%S;%%A"
            SET "glow.%%S=%%B"
        )
    )

    %$show%
)
GOTO :EOF

:MAKE_PLATES
SETLOCAL
FOR %%V in (hex spaces directions names start before next limit frames keys frame clock kicks) DO (
    SET "%%V="
)

SET /A "columns=rows * 2, thick=8, space=(rows + 7) / 4 * 8, gap=2"
IF %rows% GTR 6 (
    SET /A "thick=rows / 7 * 16, space=rows * 2 / 7 * 16, gap=5"
)

SET "edges="
FOR /L %%U in (0, 1, 7) DO (
    SET "edges=!edges!, d=door - %%U - wall, low=wall + (d & d >> 31), d=low - floor, low-=d & d >> 31, d=low - from - %%U, low-=d & d >> 31"
    SET "edges=!edges!, d=roof - %%U - high, top=high + (d & d >> 31), d=to + %%U - top, top+=d & d >> 31, d=top - low, top-=d & d >> 31"
    SET "edges=!edges!, up%%U=(65536 >> low) - (65536 >> top) & ~(%%U - skip >> 31), down%%U=(1 << top) - (1 << low) & ~(%%U - skip >> 31)"
)

SET "sixel=?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
SET "letters=+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
SET "font=~~~~~~~~/FN^~~~~~/????@BFN;~}{wo_/~~~~~~~}/NNNNNNNN;//BBBBBBBB;?{{{{{{"
SET "glyph.0.0.0.0.0.0.0.0= "
SET "modes.full=7 7 7 7"
SET "shape.full=    "
SET "count=0"

>rings.%id% (
    FOR %%K in (0 1 2) DO (
        CALL :MAKE_PLATE_RING %%K
    )
)
>font.%id% ECHO %\e%P1;7;1;8;0;2;16;0{ @!font!%\e%\%\e%( @
>>rings.%id% ECHO %\e%[m%\e%(B
COPY /B font.%id% + rings.%id% cycle.%id% >NUL
MOVE /Y cycle.%id% "%file%" >NUL
GOTO :EOF

:MAKE_PLATE_RING <ring>
SET /A "first=16 + %1 * 16, outY=rows * 16 + 8 - (2 - %1) * space, outX=outY - 4, inY=outY - thick, inX=outX - thick"
IF %inY% LSS 8 (
    GOTO :EOF
)

IF %rows% GTR 6 (
    SET /A "outD=((rows * 16 + 8) * 142 / 100 - 4) / 16 * 16 + 12 - (2 - %1) * ((space * 141 / 100 + 4) / 16 * 16)"
) else (
    SET /A "outD=outY * 134 / 100 / 8 * 8 + 4"
)
SET /A "inD=outD - (thick * 141 / 100 + 4) / 8 * 8, cutX=(outY * 23 / 100 + 4) / 8 * 8 - 4, cutY=(outY * 23 / 100 + 12) / 16 * 16 - 8, cutD=(outY * 28 / 100 - 4) / 16 * 16 + 12"

SET "ring="
FOR /L %%Y in (0, 1, %rows%) DO (
    FOR /L %%X in (0, 1, %columns%) DO (
        SET /A "x=%%X * 8 - 4, y=%%Y * 16 - 8, outside=(outY - 1 - y | outX - 1 - x | outD - 2 - x - y | ~(inY - 16 - y | inX - 8 - x | inD - 23 - x - y)) >> 31"
        IF "!outside!" == "0" (
            SET /A "d=x - y, lean=d - 4, slant=(lean - cutD & -lean - cutD) >> 31, half=lean >> 31, part=slant & 2 | ~slant & (half & 1 + (x - cutX >> 31) | ~half & 3 - (y - cutY >> 31)), from=-99, to=99, floor=0, skip=0"
            IF "!part!" == "1" (
                SET /A "from=d + cutD + gap, skip=(x - cutX - 1 >> 31) & 4"
            )
            IF "!part!" == "2" (
                SET /A "from=d - cutD + gap + 1, to=d + cutD - gap"
            )
            IF "!part!" == "3" (
                SET /A "to=d - cutD - gap + 1, floor=(y - cutY - 1 >> 31) & 4"
            )

            SET "key=full"
            SET /A "d=outY - y - 16, high=16 + (d & d >> 31), roof=outD - 1 - x - y, wall=inY - y & x - inX >> 31, door=inD - 1 - x - y, partly=(high - 16 | roof - 23 | to - 16 | -7 - from | -floor | -skip | -wall & -door) >> 31"
            IF not "!partly!" == "0" (
                SET /A "d=0%edges%"
                SET "key=!up0!.!up1!.!up2!.!up3!.!up4!.!up5!.!up6!.!up7!"
                IF not defined shape.!key! (
                    CALL :ADD_SHAPE
                )
            )

            SET /A "up=center - %%Y, down=center + %%Y, left=middle - %%X, right=middle + %%X, topRight=first + part, topLeft=first + (16 - part & 15), lowRight=first + 8 - part, lowLeft=first + 8 + part"
            FOR %%K in (!key!) DO (
                FOR /F "tokens=1-4" %%A in ("!modes.%%K!") DO (
                    SET "ring=!ring!%\e%[!up!;!right!H%\e%[%%A;38;5;!topRight!m!shape.%%K:~0,1!%\e%[!up!;!left!H%\e%[%%B;38;5;!topLeft!m!shape.%%K:~1,1!"
                    SET "ring=!ring!%\e%[!down!;!right!H%\e%[%%C;38;5;!lowRight!m!shape.%%K:~2,1!%\e%[!down!;!left!H%\e%[%%D;38;5;!lowLeft!m!shape.%%K:~3,1!"
                )
            )
            IF not "!ring:~4000,1!" == "" (
                ECHO !ring!
                SET "ring="
            )
        )
    )
)
IF defined ring (
    ECHO !ring!
)
GOTO :EOF

:ADD_SHAPE
SET "modes="
SET "shape="
CALL :ADD_GLYPH up0 up1 up2 up3 up4 up5 up6 up7
CALL :ADD_GLYPH up7 up6 up5 up4 up3 up2 up1 up0
CALL :ADD_GLYPH down0 down1 down2 down3 down4 down5 down6 down7
CALL :ADD_GLYPH down7 down6 down5 down4 down3 down2 down1 down0
SET "modes.%key%=%modes%"
SET "shape.%key%=!shape!"
GOTO :EOF

:ADD_GLYPH <column> <column> <column> <column> <column> <column> <column> <column>
SET /A "swap=-(%1 & 1) & 65535, mode=27 - (%1 & 1) * 20, a=%1 ^ swap, b=%2 ^ swap, c=%3 ^ swap, d=%4 ^ swap, e=%5 ^ swap, f=%6 ^ swap, g=%7 ^ swap, h=%8 ^ swap"
SET "bits=%a%.%b%.%c%.%d%.%e%.%f%.%g%.%h%"
SET "modes=%modes% %mode%"

IF not defined glyph.%bits% (
    SET "glyph.%bits%=!letters:~%count%,1!"
    SET /A "count+=1"
    SET "one="
    SET "two="
    SET "three="
    FOR %%V in (%bits:.= %) DO (
        SET /A "a=%%V & 63, b=%%V >> 6 & 63, c=%%V >> 12"
        FOR /F "tokens=1-3" %%A in ("!a! !b! !c!") DO (
            SET "one=!one!!sixel:~%%A,1!"
            SET "two=!two!!sixel:~%%B,1!"
            SET "three=!three!!sixel:~%%C,1!"
        )
    )
    SET "font=!font!;!one!/!two!/!three!"
)
SET "shape=!shape!!glyph.%bits%!"
GOTO :EOF

:SET_METER
SET /A "long=wide - 11, step=(tall - 1) / 5, y=2 + step / 2"
IF %long% LSS 1 (
    SET "long=1"
)
IF %step% LSS 1 (
    SET "step=1"
)

SET "slashes=/"
FOR /L %%# in (2, 1, %long%) DO (
    SET "slashes=!slashes!/"
)

SET "label="
SET "track="
SET "meters="
FOR %%M in ("h lead 31 32 33" "l bass 34 35 36" "x kick 34 35 36" "s snare 37 90 91" "o hat 37 90 91") DO (
    IF !y! LEQ %tall% (
        FOR /F "tokens=1-5" %%A in (%%M) DO (
            SET "meters=!meters! %%A"
            SET "label=!label!%\e%[!y!;2H%%B"
            SET "track=!track!%\e%[!y!;9H%\e%[%%Dm!slashes!"
            SET "row.%%A=!y!"
            SET "bright.%%A=%\e%[%%Cm"
            SET "dark.%%A=%\e%[%%Dm"
            SET "mark.%%A=%\e%[%%Em|%\e%[%%Dm/"
        )
    )
    SET /A "y+=step"
)
GOTO :EOF

:METER
<NUL SET /P "=%label%%\e%P1;15;1;8;0;2;16;0{ @??Gwwwwo/~{o?BN~~/@@@@???@%\e%\%\e%P1;92;1;8;0;2;16;0{ @???{{/???~~/???BB%\e%\%\e%( @"
SET "palette=;1;#00c8ff;2;#0a2a33;3;#66deff;4;#ff0096;5;#330a22;6;#ff66c0;7;#ffbe00;8;#33280a;9;#ffd866"
SET "fix=!track!"
FOR %%M in (%meters%) DO (
    SET /A "level.%%M=0, was.%%M=1, peak.%%M=1"
    SET "fix=!fix!%\e%[!row.%%M!;9H%\e%[97m/"
)
SET "track="
SET "label="

FOR /L %%# in (1, 1, %frames%) DO IF defined playing (
    %$clock%
    SET /A "part=frame & 1"
    SET "screen=!fix!"
    SET "fix="

    %$notes% (
        SET "level.%%A=%%C"
    )

    FOR %%M in (%meters%) DO (
        SET /A "size=level.%%M * (long - 1) / 127 + 1, change=size - was.%%M, was.%%M=size, level.%%M=level.%%M * 15 / 16"
        IF not "!change!" == "0" (
            SET /A "more=change & ~(change >> 31), less=more - change, x=size - more + 8"
            FOR /F "tokens=1,2" %%A in ("!more! !less!") DO (
                SET "screen=!screen!%\e%[!row.%%M!;!x!H!bright.%%M!!slashes:~0,%%A!%\e%[97m/!dark.%%M!!slashes:~0,%%B!"
            )
        )

        IF !size! GEQ !peak.%%M! (
            SET "peak.%%M=!size!"
        ) else IF "!part!" == "0" (
            SET /A "x=peak.%%M + 7, peak.%%M-=1"
            IF "!size!" == "!peak.%%M!" (
                SET /A "x+=1"
                SET "screen=!screen!%\e%[!row.%%M!;!x!H!dark.%%M!/"
            ) else (
                SET "screen=!screen!%\e%[!row.%%M!;!x!H!mark.%%M!"
            )
        )
    )

    %$show%
)
<NUL SET /P "=%\e%(B"
GOTO :EOF

:SET_SCOPE
<NUL SET /P "=%\e%P1;33;1;8;0;2;16;0{ @EEEEEEEE;________/@@@@@@@@;/WWWWWWWW;//EEEEEEEE;E}~BB~}E/?@BBBB@;_w{KK{w_/@FNKKNF@;/W}~BB~}W/?@BBBB@;/?w{KK{w/EFNKKNFE;E}~~~~}E/?@BBBB@;_w{{{{w_/@FNNNNF@;/W}~~~~}W/?@BBBB@;/?w{{{{w/EFNNNNFE;EEE}{/???~~/???NN;____/@@@~~/???NN;/WWWwo/???NN;//EEEMK;EEEFB;___~~/@@@@;???~~/WWW^N;???~~/???~~/EEEFB;???~~/???~~/???NN;???BFEEE;???~~___/????@@@@;???~~/???N^WWW;???~~/???~~/???BFEEE;;;;;;;;???{}EEE/???~~/???NN;????____/???~~@@@/???NN;/???owWWW/???NN;//???KMEEE;EEE}{___/????@@@@;EEE}{/???N^WWW;EEE}{/???~~/???BFEEE;___{}EEE/@@@@;____/@@@N^WWW;____/@@@~~/???BFEEE;???{}EEE/WWW^N;????____/WWW^N@@@;/WWWwo/???BFEEE;???{}EEE/???~~/EEEFB;????____/???~~@@@/EEEFB;/???owWWW/EEEFB%\e%\"
SET /A "right=wide - 1, edge=wide - 2"
SET "border=%\e%[38;5;240m%\e%[2;2H┌%\e%[2;%right%H┐%\e%[%tall%;2H└%\e%[%tall%;%right%H┘"
SET "wipe=%\e%[2;3;%tall%;%edge%$z%\e%( @"

SET "ready="
SET "folder=..\scope.%wide%x%tall%"
IF %wide% GTR 8 (
    START /B /LOW "" CMD /D /C .\pane.bat MAKE_WAVES 2>NUL
)
GOTO :EOF

:SCOPE
<NUL SET /P "=%border%"
SET /A "loud.h=0, loud.l=0, loud.x=0"

FOR /L %%# in (1, 1, %frames%) DO IF defined playing (
    %$clock%
    SET "screen="

    %$notes% (
        SET /A "loud.%%A=%%C * 48 + 2000"
    )

    IF defined ready (
        SET /A "loud.h=loud.h * 20 / 21, loud.l=loud.l * 20 / 21, loud.x=loud.x * 20 / 21, lead=loud.h / 1400 + 1, bass=loud.l / 1400 + 1, kick=loud.x / 1400 + 1, turn=frame %% 48"
        FOR %%T in (!turn!) DO (
            FOR /F "usebackq tokens=1-4" %%A in ("%folder%.%%T.txt") DO (
                IF "%%A" == "!kick!" (
                    SET "far=%%B"
                )
                IF "%%A" == "!bass!" (
                    SET "mid=%%C"
                )
                IF "%%A" == "!lead!" (
                    SET "near=%%D"
                )
            )
        )
        SET "screen=%wipe%!far!!mid!!near!%\e%(B"
    ) else IF exist "%folder%.47.txt" (
        SET "ready=1"
    )

    %$show%
)
GOTO :EOF

:MAKE_WAVES
CALL :CLEAR_VARIABLES tall wide id folder
SETLOCAL ENABLEDELAYEDEXPANSION
SET /A "rows=tall - 1, middle=rows * 2, swing=(rows * 5 + 1) / 3, most=swing + 1, line=middle / 4 + 2, span=wide - 5, zoom=wide / 60 + 1, longest=zoom * 3, cycle=zoom * 48"

SET "flats=ABCD"
SET "nodes=ABCDEFGHIJKL"
SET "jumps=AefghBijklCmnopD"
SET "leave=MNOPQRST"
SET "arrive=VWXYabcd"
SET "down="
SET "up="
FOR /L %%# in (1, 1, %rows%) DO (
    SET "down=!down!%\e%[D%\e%[BU"
    SET "up=!up!%\e%[D%\e%[AU"
)

FOR /L %%N in (0, 1, 11) DO (
    SET /A "flat=%%N & 3"
    SET "run=!nodes:~%%N,1!"
    FOR %%F in (!flat!) DO (
        FOR /L %%W in (2, 1, %longest%) DO (
            SET "flat.%%W.%%N=!run!"
            SET "run=!run!!flats:~%%F,1!"
        )
    )
)

FOR /L %%F in (0, 1, 3) DO (
    FOR /L %%C in (-%most%, 1, %most%) DO (
        SET /A "from=%%F, to=%%F + %%C & 3, height=(%%F + %%C - to) / 4, jump=%%F * 4 + to, pipes=(height - 1) * 7"
        SET "way=down"
        SET "step=%\e%[D%\e%[B"
        IF !height! LSS 0 (
            SET /A "from+=4, to+=4, pipes=(-height - 1) * 7"
            SET "way=up"
            SET "step=%\e%[D%\e%[A"
        )
        FOR /F "tokens=1-5" %%V in ("!from! !to! !jump! !pipes! !way!") DO (
            IF "!height!" == "0" (
                SET "move.%%F.%%C=!jumps:~%%X,1!"
            ) else (
                SET "move.%%F.%%C=!leave:~%%V,1!!%%Z:~0,%%Y!!step!!arrive:~%%W,1!"
            )
        )
    )
)

FOR /L %%H in (0, 1, 23) DO (
    <measured.%id% SET /P "measured="
    IF not "!measured!" == "%tall% %wide%" (
        GOTO :EOF
    )
    SET /A "odd=%%H * 2 + 1"
    IF not exist "%folder%.!odd!.txt" (
        CALL :MAKE_WAVE %%H
    )
)
GOTO :EOF

:MAKE_WAVE <half>
SETLOCAL
SET /A "even=%1 * 2, odd=even + 1, against=24 - %1, small=zoom * 2, large=zoom * 3"
SET "waves="far %large% %1 1 255 190 0" "mid %large% %against% 0 255 0 150""
FOR %%T in (%even% %odd%) DO (
    IF %%T LSS 16 (
        SET "waves=!waves! "near.%%T %small% %%T 0 0 210 255""
    ) else (
        SET /A "same=%%T - 16"
        FOR /F "usebackq tokens=1,4" %%A in ("%folder%.!same!.txt") DO (
            SET "near.%%T.%%A=%%B"
        )
    )
)

FOR %%W in (!waves!) DO (
    FOR /F "tokens=1-7" %%A in (%%W) DO (
        SET /A "shift=%%C * zoom, first=3 + (shift + cycle - 3) %% %%B, last=wide - 1 - %%B, before=first - 2, after=(wide - 1 - first) %% %%B + 1, flat=middle & 3"
        FOR /L %%L in (1, 1, 6) DO (
            SET /A "bright=%%L * 12 + 28, red=%%E * bright / 100, green=%%F * bright / 100, blue=%%G * bright / 100, y.%%L=middle"
            FOR /F "tokens=1,2" %%P in ("!before! !flat!") DO (
                SET "%%A.%%L=%\e%[38;2;!red!;!green!;!blue!m%\e%[%line%;3H!flat.%%P.%%Q!"
            )
        )

        FOR /L %%X in (!first!, %%B, !last!) DO (
            SET /A "sample=(%%X - shift + cycle) / %%B + %%D & 7, side=sample & 3, peak=side >> 1 & ~side, place=%%X - 3, force=place * (span - place) * 6400 / (span * span)"
            IF !force! GTR 1000 (
                SET "force=1000"
            )
            SET /A "force=force * side * (4 - side) / 4 * (1 - (sample >> 2) * 2)"
            FOR /L %%L in (1, 1, 6) DO (
                SET /A "from=y.%%L & 3, change=y.%%L, y.%%L=(middle * 7000 + 3500 - swing * (%%L + 1) * force) / 7000, change=y.%%L - change, flat=(y.%%L & 3) + peak * (%%L / 5 * 4 + 4)"
                FOR /F "tokens=1-3" %%P in ("!from! !change! !flat!") DO (
                    SET "%%A.%%L=!%%A.%%L!!move.%%P.%%Q!!flat.%%B.%%R!"
                )
            )
        )

        FOR /L %%L in (1, 1, 6) DO (
            SET /A "flat=y.%%L & 3"
            FOR /F "tokens=1,2" %%P in ("!after! !flat!") DO (
                SET "%%A.%%L=!%%A.%%L!!flat.%%P.%%Q!"
            )
        )
    )
)

FOR %%T in (%even% %odd%) DO (
    >wave.%id% (
        FOR /L %%L in (1, 1, 6) DO (
            ECHO %%L !far.%%L! !mid.%%L! !near.%%T.%%L!
        )
    )
    MOVE /Y wave.%id% "%folder%.%%T.txt" >NUL
)
GOTO :EOF

:SET_ISO
SET /A "rows=tall - 1, widest=wide / 2 - 1, size=1"
FOR %%M in (18 %widest%) DO (
    IF !rows! GTR %%M (
        SET "rows=%%M"
    )
)
IF %rows% GTR 11 (
    SET /A "rows/=2, size=2"
) else IF %rows% GTR 9 (
    SET "rows=9"
) else IF %rows% LSS 1 (
    SET "rows=1"
)
SET /A "bottom=rows - 1, left=wide / 2 / size - rows + 1, top=(tall - rows * size) / 2 + 2"

SET "double="
IF "%size%" == "2" (
    FOR /L %%Y in (0, 1, %bottom%) DO (
        SET /A "y=top + %%Y * 2, below=y + 1"
        SET "double=!double!%\e%[!y!H%\e%#3%\e%[!below!H%\e%#4"
    )
)

FOR /L %%L in (0, 1, 7) DO (
    SET "light.%%L="
    FOR /L %%Y in (0, 1, %bottom%) DO (
        SET /A "index=%%Y + 16, white=350 + 65 * %%L, red=255 * %%Y / rows, green=220 - red * 220 / 255, blue=255 - red * 105 / 255"
        SET /A "red=(red + (255 - red) * white / 1000) * 2, green=(green + (255 - green) * white / 1000) * 2, blue=(blue + (255 - blue) * white / 1000) * 2"
        FOR /F "tokens=1-3" %%A in ("!red! !green! !blue!") DO (
            SET "light.%%L=!light.%%L!;!index!;#!hex:~%%A,2!!hex:~%%B,2!!hex:~%%C,2!"
        )
    )
)

SET "folder=..\lines.%wide%x%tall%"
START /B /LOW "" CMD /D /C .\pane.bat MAKE_FRAMES 2>NUL
GOTO :EOF

:ISO
SETLOCAL
SET "palette=%light.0%"
SET /A "turn=0, bend=0, way=1, light=-1"
IF defined double (
    <NUL SET /P "=%double%"
)
FOR %%V in (hex spaces directions names double rows widest bottom size left top) DO (
    SET "%%V="
)

FOR /L %%# in (1, 1, %frames%) DO IF defined playing (
    %$clock%
    SET "screen="

    %$notes% (
        IF "%%A" == "%beat%" (
            SET /A "bend=3, way=-way, light=7"
        ) else IF !light! LSS 3 (
            SET "light=3"
        )
    )

    SET /A "part=frame & 1"
    IF "!part!" == "0" (
        SET /A "turn=turn + 1 & 15, pose=bend * way"
        SET "file=%folder%.!turn!.!pose!.txt"
        IF not exist "!file!" (
            SET "file=%folder%.!turn!.0.txt"
        )
        IF exist "!file!" (
            FOR /F "usebackq delims=" %%P in ("!file!") DO (
                SET "screen=%%P"
            )
        )
        IF !bend! GTR 0 (
            SET /A "bend-=1"
        )
    )

    IF !light! GEQ 0 (
        FOR %%L in (!light!) DO (
            SET "palette=!palette!!light.%%L!"
        )
        SET /A "light-=1"
    )

    %$show%
)
GOTO :EOF

:MAKE_FRAMES
SETLOCAL ENABLEDELAYEDEXPANSION
CALL :CLEAR_VARIABLES id tall wide rows bottom size top left folder

SET "faces="0 1 2 0 10" "0 1 5 1 11" "0 2 3 2 12" "0 3 4 3 13" "0 4 5 4 14" "1 2 10 5 15" "1 5 9 6 16" "1 9 10 7 17" "2 3 11 8 18" "2 10 11 9 19""
SET "edges="0 1 0 1" "0 2 0 2" "0 3 2 3" "0 4 3 4" "0 5 1 4" "1 2 0 5" "1 5 1 6" "1 9 6 7" "1 10 5 7" "2 3 2 8" "2 10 5 9" "2 11 8 9" "3 4 3 17" "3 7 17 16" "3 11 8 16" "4 5 4 19" "4 7 17 15" "4 8 19 15" "5 8 19 18" "5 9 6 18" "6 7 10 11" "6 8 10 12" "6 9 12 13" "6 10 13 14" "6 11 11 14" "7 8 15 10" "7 11 16 11" "8 9 18 12" "9 10 7 13" "10 11 9 14""
SET "sixel=?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
SET "letters=&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
SET "stripe.0= "
SET "stripe.1=#"
SET "stripe.3=$"
SET "stripe.7=%%"
FOR %%V in (0 1 3 7) DO (
    SET "hash=0"
    FOR /L %%U in (0, 1, 7) DO (
        SET /A "hash=hash * 31 + %%V * 0x1111"
    )
    SET "shape.!hash!=!stripe.%%V!"
)

SET "begin="
SET "draw="
SET "split="
SET "values="
SET "hash=0"
FOR /L %%U in (0, 1, 7) DO (
    SET /A "dot=%%U * 16, first=dot + 20, last=21 - dot, end=-1 - dot"
    SET "begin=!begin!, f%%U=(f%%U >> 16 & 7) * 0x11111, l%%U=0"
    SET "draw=!draw!, i=h + (j + !dot!) * %%F / %%E, l%%U|=c & (-1 << (i - %%G >> 4 & ~(i - %%G >> 31) & 31) & i - %%G - 256 >> 31) & ~(-1 << (i + %%G >> 4 & ~(i + %%G >> 31) & 31) & i + %%G - 256 >> 31) & ~(j + !first! | %%E + !last! - j) >> 31"
    SET "draw=!draw!, f%%U^^=%%H & -(1 << (i >> 4 & 15)) & ~(i | 255 - i | j + !dot! | %%E + !end! - j) >> 31"
    SET "hash=(!hash!) * 31 + ((f%%U | l%%U) & 65535)"
    SET "split=!split!, k%%U=(f%%U | l%%U) & 63, m%%U=(f%%U | l%%U) >> 6 & 63, n%%U=(f%%U | l%%U) >> 12 & 15"
    SET "values=!values! ^!k%%U^! ^!m%%U^! ^!n%%U^!"
)
SET "few=, count=0"
FOR %%U in (0 2 4 6) DO (
    SET /A "dot=%%U + 1"
    SET "few=!few!, n=((f%%U | l%%U) & 65535 | (f!dot! | l!dot!) << 16) ^^ back * 0x11111111, n-=n >> 1 & 0x55555555, n=(n & 0x33333333) + (n >> 2 & 0x33333333), count+=(n + (n >> 4) & 0x0F0F0F0F) * 0x01010101 >> 24"
)

FOR %%P in (0 1 -1 2 -2 3 -3) DO (
    FOR /L %%T in (0, 1, 15) DO (
        SET "file=%folder%.%%T.%%P.txt"
        <measured.%id% SET /P "measured="
        IF not "!measured!" == "%tall% %wide%" (
            GOTO :EOF
        )
        IF not exist "!file!" (
            CALL :MAKE_ISO %%T %%P
        )
    )
)
GOTO :EOF

:MAKE_ISO <turn> <pose>
SETLOCAL
SET /A "parts=4, bent=170 * %2 / 3, big=(rows * 2 - 1) * (86 + 14 * %2 * %2 / 9), half=rows * 128, columns=rows * 2 - 1"
IF "%2" == "0" (
    SET "parts=1"
) else IF %2 LSS 0 (
    SET /A "bent=500 * %2 / 3"
)
IF not "%rows% %2" == "9 3" (
    SET "few=, count=5"
)

>frame.%id% (
    FOR %%V in (begin draw hash few split values faces edges folder) DO (
        SET "%%V="
    )

    SET /A "x0=0, y0=-900, z0=-435, x6=0, y6=900, z6=435"
    FOR /L %%K in (1, 1, 5) DO (
        SET /A "spot=%%K * 16 + %1, a=spot %% 40, a*=40 - a, z=3576 * a / (2000 - a) * (1 - spot / 40 %% 2 * 2), opposite=%%K + 6"
        SET /A "spot+=20, a=spot %% 40, a*=40 - a, x%%K=3576 * a / (2000 - a) * (1 - spot / 40 %% 2 * 2), y%%K=(-447 * 900 - z * 435) / 1000, z%%K=(z * 900 - 447 * 435) / 1000"
        FOR %%N in (!opposite!) DO (
            SET /A "x%%N=-x%%K, y%%N=-y%%K, z%%N=-z%%K"
        )
    )
    FOR %%F in (%faces%) DO (
        FOR /F "tokens=1-5" %%A in (%%F) DO (
            SET /A "z=z%%A + z%%B + z%%C, light=z * 62 - (x%%A + x%%B + x%%C) * 50 - (y%%A + y%%B + y%%C) * 60"
            SET /A "face%%D=-z >> 31 & (1 | 109999 - light >> 31 & 2 | 183999 - light >> 31 & 4), face%%E=z >> 31 & (1 | 109999 + light >> 31 & 2 | 183999 + light >> 31 & 4)"
        )
    )
    FOR /L %%K in (0, 1, %parts%) DO (
        SET /A "size%%K=big * (1000 + bent * 4 * %%K * (parts - %%K) / (parts * parts)) / 1000"
    )

    FOR %%E in (%edges%) DO (
        FOR /F "tokens=1-4" %%A in (%%E) DO (
            SET /A "seen=face%%C | face%%D, change=(face%%C ^ face%%D) * 0x11111, oldX=half + x%%A * size0 / 1000 * 64 / 100, oldY=half + y%%A * size0 / 1000 * 64 / 100"
            IF not "!seen!" == "0" (
                FOR /L %%K in (1, 1, %parts%) DO (
                    SET /A "n=parts - %%K, x=half + (x%%A * n + x%%B * %%K) / parts * size%%K / 1000 * 64 / 100, y=half + (y%%A * n + y%%B * %%K) / parts * size%%K / 1000 * 64 / 100"
                    SET /A "side=x - oldX >> 31, way=side | 1, a=(x - oldX) * way, fill=change & -a >> 31, a+=a - 1 >> 31 & 1, b=(y - oldY) * way, j=(x & side) + (oldX & ~side), h=(y & side) + (oldY & ~side), w=b * (b >> 31 | 1) * 13 / a + 12"
                    SET /A "e=h + (b & b >> 31) - 12, m=h + (b & ~(b >> 31)) + 12, from=j - 13 >> 7, from-=from & from >> 31, to=j + a + 13 >> 7, to+=columns - to & columns - to >> 31, oldX=x, oldY=y"
                    SET "stroke%%A_%%B_%%K=!a! !b! !w! !fill! !j! !h! !e! !m!"
                    FOR /L %%C in (!from!, 1, !to!) DO (
                        SET /A "i=h + (%%C * 128 - j) * b / a, k=h + (%%C * 128 + 128 - j) * b / a, n=i - k, l=k + (n & n >> 31) - w, l-=l - e & l - e >> 31, l=l + 8 >> 8, l-=l & l >> 31, k+=(n & ~(n >> 31)) + w, k+=m - k & m - k >> 31, k=k + 8 >> 8, k+=bottom - k & bottom - k >> 31"
                        FOR /L %%R in (!l!, 1, !k!) DO (
                            SET "square%%C_%%R=!square%%C_%%R! %%A_%%B_%%K"
                        )
                    )
                )
            )
        )
    )

    <NUL SET /P "=%\e%P1;3;1;8;0;2;16;0{ @PPPPPPPP/CCCCCCCC/@@@@@@@@;rrrrrrrr/KKKKKKKK/BBBBBBBB;vvvvvvvv/\\\\\\\\/FFFFFFFF"
    SET "shapes=0"
    FOR /L %%C in (0, 1, %columns%) DO (
        SET /A "f0=0, f1=0, f2=0, f3=0, f4=0, f5=0, f6=0, f7=0"
        FOR /L %%R in (0, 1, %bottom%) DO (
            SET "count=0"
            IF defined square%%C_%%R (
                SET /A "%begin:~2%"
                FOR %%S in (!square%%C_%%R!) DO (
                    FOR /F "tokens=1-8" %%E in ("!stroke%%S!") DO (
                        SET /A "j=%%C * 128 + 8 - %%I, h=%%J - %%R * 256 + 8, k=%%K - %%R * 256 + 8, m=248 - %%L + %%R * 256, c=(1 << (256 - (m & ~(m >> 31)) >> 4)) - (1 << ((k & ~(k >> 31)) >> 4))%draw%"
                    )
                )
                SET /A "back=f3 >> 16 & 7, hash=%hash%%few%"
            )
            IF !count! GTR 4 (
                FOR %%V in (!hash!) DO (
                    IF not defined shape.%%V (
                        FOR %%N in (!shapes!) DO (
                            SET "shape.%%V=!letters:~%%N,1!"
                        )
                        SET /A "shapes+=1%split%"
                        FOR /F "tokens=1-24" %%A in ("%values%") DO (
                            <NUL SET /P "=;!sixel:~%%A,1!!sixel:~%%D,1!!sixel:~%%G,1!!sixel:~%%J,1!!sixel:~%%M,1!!sixel:~%%P,1!!sixel:~%%S,1!!sixel:~%%V,1!/!sixel:~%%B,1!!sixel:~%%E,1!!sixel:~%%H,1!!sixel:~%%K,1!!sixel:~%%N,1!!sixel:~%%Q,1!!sixel:~%%T,1!!sixel:~%%W,1!/!sixel:~%%C,1!!sixel:~%%F,1!!sixel:~%%I,1!!sixel:~%%L,1!!sixel:~%%O,1!!sixel:~%%R,1!!sixel:~%%U,1!!sixel:~%%X,1!"
                        )
                    )
                    SET "text%%R=!text%%R!!shape.%%V!"
                )
            ) else (
                SET /A "back=f3 >> 16 & 7"
                FOR %%V in (!back!) DO (
                    SET "text%%R=!text%%R!!stripe.%%V!"
                )
            )
        )
    )

    SET "picture=%\e%\%\e%( @"
    FOR /L %%Y in (0, 1, %bottom%) DO (
        SET /A "colour=%%Y + 16, y=top + %%Y * size"
        SET "picture=!picture!%\e%[!y!;%left%H%\e%[38;5;!colour!m!text%%Y!"
        IF "%size%" == "2" (
            SET /A "y+=1"
            SET "picture=!picture!%\e%[!y!;%left%H!text%%Y!"
        )
    )
    <NUL SET /P "=!picture!%\e%(B"
)
MOVE /Y frame.%id% "%file%" >NUL
GOTO :EOF

:SET_ORBIT
SET "labels=key"
IF %wide% GTR 18 (
    SET "labels=key      vel"
)

FOR /L %%L in (0, 1, 7) DO (
    SET "light.%%L="
    FOR %%B in (100 40 20) DO (
        SET /A "bright=%%B * (7 + %%L) / 14, red=(12 + 243 * bright / 100) * 2, green=(12 + 48 * bright / 100) * 2, blue=(12 + 158 * bright / 100) * 2"
        FOR /F "tokens=1-3" %%X in ("!red! !green! !blue!") DO (
            SET "light.%%L=!light.%%L! #!hex:~%%X,2!!hex:~%%Y,2!!hex:~%%Z,2!"
        )
    )
)

SET /A "bottom=tall - 1"
SET "wipe=%\e%[2;1;%bottom%;%wide%$z"
SET "ready="
SET "folder=..\orbit.%wide%x%tall%"
IF %wide% GTR 8 IF %tall% GTR 5 (
    START /B /LOW "" CMD /D /C .\pane.bat MAKE_SPACE 2>NUL
)
GOTO :EOF

:ORBIT
<NUL SET /P "=%\e%]4;20;#2f2956;21;#564d83;22;#9486cc;23;#005aa0;24;#78dcff%\e%\%\e%[%tall%;2H%gray%%labels%"
SET /A "size=50, bass=0, rush=0, fly=0"
SET "wasTilt="
SET "wasTick="

FOR /L %%# in (1, 1, %frames%) DO IF defined playing (
    %$clock%
    SET "say="

    %$notes% (
        SET /A "size=size + (85 - size) / 2, tone=%%B %% 12 * 2, octave=%%B / 12 - 1, hard=%%C * 99 / 127 + 100"
        IF "%%A" == "%beat%" (
            SET /A "size=100, rush=96"
        )
        IF "%%A" == "l" (
            SET /A "bass=%%C * 69"
        )

        IF not "%%A" == "x" (
            FOR %%T in (!tone!) DO (
                SET "say=%\e%[%tall%;6H%\e%[97m!names:~%%T,2!!octave! "
            )
            IF %wide% GTR 18 (
                SET "say=!say!%\e%[%tall%;15H0.!hard:~1! "
            )
        )
    )

    SET /A "size=size - (size - 35) / 8, bass=bass * 9 / 10, rush=rush * 6 / 7, fly=fly + 1 + rush / 16 & 63, turn=frame & 31, level=(size - 35) / 9, tilt=bass / 1000, tick=frame / 4"
    SET "screen=!say!"

    IF defined ready (
        IF not "!tilt!.!tick!" == "!wasTick!" (
            SET "wasTick=!tilt!.!tick!"
            SET /A "a=16 + (0 - tick & 3), b=16 + (1 - tick & 3), c=16 + (2 - tick & 3), d=16 + (3 - tick & 3)"
            FOR %%T in (!tilt!) DO (
                FOR /F "tokens=1-3" %%A in ("!light.%%T!") DO (
                    SET "palette=;!a!;%%A;!b!;%%B;!c!;%%C;!d!;%%C"
                )
            )
        )

        IF not "!tilt!" == "!wasTilt!" (
            SET "wasTilt=!tilt!"
            FOR /F "usebackq delims=" %%R in ("%folder%.ring.!tilt!.txt") DO (
                SET "ring=%%R"
            )
        )

        FOR /F "usebackq tokens=1*" %%A in ("%folder%.stars.!fly!.txt" "%folder%.ball.!turn!.txt") DO (
            IF "%%A" == "stars" (
                SET "stars=%%B"
            ) else IF "%%A" == "!level!" (
                SET "ball=%%B"
            )
        )
        SET "screen=%wipe%!stars!!ring!!ball!!say!"
    ) else IF exist "%folder%.ball.31.txt" (
        SET "ready=1"
    )

    %$show%
)
GOTO :EOF

:MAKE_SPACE
CALL :CLEAR_VARIABLES tall wide id folder
SETLOCAL ENABLEDELAYEDEXPANSION
SET /A "center=tall / 2, middle=wide / 2, radius=(tall - 3) * 500, widest=(wide - 4) * 250, reach=(center - 2) * 12, most=(wide - 2) * 5 / 2"
IF %radius% GTR %widest% (
    SET "radius=%widest%"
)
IF %reach% GTR %most% (
    SET "reach=%most%"
)

FOR /L %%I in (0, 1, 63) DO (
    SET /A "a=%%I & 31, a*=32 - a, sin.%%I=4096 * a / (1280 - a) * (1 - (%%I >> 5) * 2)"
    SET /A "c=%%I + 16 & 63, a=c & 31, a*=32 - a, cos.%%I=4096 * a / (1280 - a) * (1 - (c >> 5) * 2)"
)

FOR /L %%P in (1, 1, 18) DO (
    SET /A "height.%%P=(%%P * 2 - 19) * 1000 / 19, spot.%%P=%%P * 13, wideness=1000"
    FOR /L %%# in (1, 1, 8) DO (
        SET /A "wideness=(wideness + (1000000 - height.%%P * height.%%P) / (wideness + 1)) / 2"
    )
    SET "wide.%%P=!wideness!"
)

FOR /L %%T in (0, 1, 7) DO (
    IF not exist "%folder%.ring.%%T.txt" (
        CALL :MAKE_RING %%T
    )
)
FOR /L %%F in (0, 1, 63) DO (
    IF not exist "%folder%.stars.%%F.txt" (
        CALL :MAKE_STARS %%F
    )
)
FOR /L %%T in (0, 1, 31) DO (
    <measured.%id% SET /P "measured="
    IF not "!measured!" == "%tall% %wide%" (
        GOTO :EOF
    )
    IF not exist "%folder%.ball.%%T.txt" (
        CALL :MAKE_BALL %%T
    )
)
GOTO :EOF

:MAKE_RING <tilt>
SETLOCAL
FOR /L %%C in (0, 1, 3) DO (
    SET "part.%%C="
)
SET "was="
FOR /L %%I in (0, 1, 63) DO (
    SET /A "part=%%I >> 1 & 3, deep=sin.%%I * (25 + %1 * 8) / 100, x=middle + ((cos.%%I * 94 - deep * 34) / 100 * reach + 1029120) / 5120 - 200, y=center + ((cos.%%I * 34 + deep * 94) / 100 * reach + 2053120) / 10240 - 200"
    SET "dot=·"
    IF %%I GTR 0 IF %%I LSS 32 (
        SET "dot=•"
    )
    IF not "!x! !y!" == "!was!" (
        SET "was=!x! !y!"
        FOR %%C in (!part!) DO (
            SET "part.%%C=!part.%%C!%\e%[!y!;!x!H!dot!"
        )
    )
)
>space.%id% ECHO %\e%[38;5;16m!part.0!%\e%[38;5;17m!part.1!%\e%[38;5;18m!part.2!%\e%[38;5;19m!part.3!
MOVE /Y space.%id% "%folder%.ring.%1.txt" >NUL
GOTO :EOF

:MAKE_STARS <phase>
SETLOCAL
SET "stars.20="
SET "stars.21="
SET "stars.22="
FOR /L %%S in (1, 1, 34) DO (
    SET /A "near=%%S * 19 + %1 & 63, far=64 - near, x=middle + (%%S * 379 %% 2001 - 1000) * wide / far * 27 / 2000, y=center + (%%S * 941 %% 2001 - 1000) * tall / far * 27 / 2000, colour=20 + near / 22"
    SET "dot=·"
    IF "!colour!" == "22" (
        SET "dot=•"
    )
    IF !x! GTR 0 IF !x! LEQ %wide% IF !y! GTR 1 IF !y! LSS %tall% (
        FOR %%C in (!colour!) DO (
            SET "stars.%%C=!stars.%%C!%\e%[!y!;!x!H!dot!"
        )
    )
)
>space.%id% ECHO stars %\e%[38;5;20m!stars.20!%\e%[38;5;21m!stars.21!%\e%[38;5;22m!stars.22!
MOVE /Y space.%id% "%folder%.stars.%1.txt" >NUL
GOTO :EOF

:MAKE_BALL <turn>
SETLOCAL
FOR /L %%L in (0, 1, 7) DO (
    SET "front.%%L="
    SET "behind.%%L="
)
FOR /L %%P in (1, 1, 18) DO (
    SET /A "spot=spot.%%P + %1 & 31"
    FOR %%S in (!spot!) DO (
        SET /A "x=wide.%%P * cos.%%S / 1024, z=wide.%%P * sin.%%S / 3072"
    )
    FOR /L %%L in (0, 1, 7) DO (
        SET /A "big=radius * (39 + %%L * 9) / 125, wideness=x * big / 1000, up=height.%%P * big / 1000, deep=z * big / 1000, right=middle + (wideness + 100250) / 500 - 200, left=middle + (100250 - wideness) / 500 - 200, low=center + (up + deep + 100500) / 1000 - 100, high=center + (up - deep + 100500) / 1000 - 100"
        SET "front.%%L=!front.%%L!%\e%[!low!;!right!H●"
        SET "behind.%%L=!behind.%%L!%\e%[!high!;!left!H•"
    )
)
>space.%id% (
    FOR /L %%L in (0, 1, 7) DO (
        ECHO %%L %\e%[38;5;23m!behind.%%L!%\e%[38;5;24m!front.%%L!
    )
)
MOVE /Y space.%id% "%folder%.ball.%1.txt" >NUL
GOTO :EOF

:SET_SPECTRUM
SET /A "left=6, rows=tall - 2, fall=1, slope=2"
IF %wide% LSS 20 (
    SET "left=2"
)
IF %rows% LSS 1 (
    SET "rows=1"
)
IF %rows% GTR 45 (
    SET "rows=45"
)
IF %rows% GTR 14 (
    SET /A "fall=2, slope=3"
)
SET /A "columns=wide - left"
IF %columns% LSS 1 (
    SET "columns=1"
)
SET /A "top=rows * 4, bottom=rows + 1, first=left - 1, final=first + columns"
SET "folder=..\spectrum.%wide%x%tall%"

CALL :MAKE_EDGES
CALL :MAKE_DROPS note "0.0 12.22 19.32 24.42 28.50"
CALL :MAKE_DROPS drum "0.0"
SET "dashes="
FOR /L %%# in (1, 1, %columns%) DO (
    SET "dashes=!dashes!─"
)
CALL :MAKE_GRID
CALL :MAKE_SHADES
GOTO :EOF

:SPECTRUM
SETLOCAL
FOR /F "usebackq" %%P in ("shades.%id%.0") DO (
    SET "screen=%\e%]4;8;#2c2e34;%%P%\e%\%axis%%scale%"
)
FOR /L %%Y in (1, 1, %rows%) DO (
    SET /A "y=%%Y + 1, index=%%Y + 9"
    FOR %%I in (!index!) DO (
        SET "screen=!screen!%\e%[!y!;%left%H!dashed:#=%%I!"
    )
    %$part%
)
<NUL SET /P "=!screen!"

SET /A "base=0, crest=0, turn=0"
SET "fills=%column%"
SET "seconds=!fills:~12!"
SET "thirds=!fills:~30!"
SET "rests=!fills:~48!"
FOR /L %%X in (%first%, 1, %final%) DO (
    SET "level.%%X=-9"
    SET "full.%%X=0"
)

FOR %%V in (hex spaces directions names column dashes colours) DO (
    SET "%%V="
)

FOR /F "usebackq tokens=1-4" %%E in ("edges.%id%") DO FOR /L %%# in (1, 1, %frames%) DO IF defined playing (
    %$clock%
    SET "screen="

    SET "step="
    IF !crest! GEQ !base! (
        SET /A "base+=fall, step=base & 3"
        IF "!step!" == "0" (
            SET /A "turn=(turn + 1) %% rows, index=(rows - turn) %% rows + 10"
            SET "fills=!fills:~-18!!fills:~0,-18!"
            SET "seconds=!fills:~12!"
            SET "thirds=!fills:~30!"
            SET "rests=!fills:~48!"
            FOR /F "tokens=1,2" %%T in ("!turn! !index!") DO (
                FOR /F "usebackq" %%P in ("shades.%id%.%%T") DO (
                    SET "palette=;%%P"
                )
                SET "screen=%\e%[2;%bottom%r%\e%[T%\e%[r%\e%[2;%left%H!dashed:#=%%U!%scale%"
            )
        )
    )

    SET "from=999"
    SET "to=0"
    %$notes% (
        SET "hits=%%B.%%C.note"
        IF "%%A" == "x" (
            SET "hits=31.%%C.drum"
        )
        IF "%%A" == "s" (
            SET /A "noise=!RANDOM! %% 20 + 88, half=%%C * 2 / 3"
            SET "hits=55.!half!.drum !noise!.!half!.drum"
        )
        IF "%%A" == "o" (
            SET /A "half=%%C / 2"
            SET "hits=118.!half!.drum"
        )

        FOR %%H in (!hits!) DO (
            FOR /F "tokens=1-3 delims=." %%P in ("%%H") DO (
                SET /A "height=%%Q * (top - 4) / 127, up=base + height, size=height * 8 / top, node=(%%P - 16) * columns / 116 + left - 1"
                SET "file=%folder%.%%R.!size!.!node!.txt"
                IF not exist "!file!" (
                    SET /A "head=999, tail=0"
                    SET "sum=drop=0"
                    FOR %%S in (%%R.!size!) DO (
                        SET /A "node-=reach.%%S"
                        FOR %%D in (!drops.%%S!) DO (
                            IF !node! GEQ %first% IF !node! LEQ %final% (
                                IF !head! GTR !node! (
                                    SET "head=!node!"
                                )
                                SET /A "tail=node + 1"
                                SET "sum=!sum!,drop=level.!node!-^!up^!+%%D,level.!node!-=drop&drop>>31"
                            )
                            SET /A "node+=1"
                        )
                    )
                    >hit.%id% ECHO !head! !tail! !sum!
                    MOVE /Y hit.%id% "!file!" >NUL
                )
                FOR /F "usebackq tokens=1-3" %%S in ("!file!") DO (
                    SET /A "%%U"
                    IF %%S LSS !from! (
                        SET "from=%%S"
                    )
                    IF %%T GTR !to! (
                        SET "to=%%T"
                    )
                )
            )
            IF !up! GTR !crest! (
                SET "crest=!up!"
            )
        )
    )

    IF !to! GTR 0 (
        IF !to! GTR %final% (
            SET "to=%final%"
        )
        SET /A "near=level.!from!, from+=1, floor=rows + 1 + base / 4"
        FOR /L %%X in (!from!, 1, !to!) DO (
            SET /A "climb=level.%%X - near, near+=climb, peak=near - (climb & climb >> 31), y=!floor! - peak / 4, at=y * 18 - 36, glyph=(peak & 3) * 9 + climb + 4, grow=(peak / 4 - full.%%X) * 18, full.%%X=peak / 4"
            IF !peak! GTR !base! (
                FOR /F "tokens=1-3" %%A in ("!at! !glyph! !grow!") DO (
                    SET "screen=!screen!%\e%[!y!;%%XH!fills:~%%A,11!!tops:~%%B,1!!seconds:~%%A,17!!middles:~%%B,1!!thirds:~%%A,17!!lows:~%%B,1!!rests:~%%A,%%C!"
                )
                %$part%
            )
        )
        SET "screen=!screen!%axis%"
        IF not "!screen:~3000,1!" == "" (
            <NUL SET /P "=!screen!"
            SET "screen="
        )
    )

    IF "!step!" == "0" (
        SET "screen=!screen!%\e%P1;6;1;8;0;2;16;0{ %%E%\e%\"
    ) else IF "!step!" == "1" (
        SET "screen=!screen!%\e%P1;6;1;8;0;2;16;0{ %%F%\e%\"
    ) else IF "!step!" == "2" (
        SET "screen=!screen!%\e%P1;6;1;8;0;2;16;0{ %%G%\e%\"
    ) else IF defined step (
        SET "screen=!screen!%\e%P1;6;1;8;0;2;16;0{ %%H%\e%\"
    )
    %$show%
)
<NUL SET /P "=%\e%(B"
GOTO :EOF

:MAKE_EDGES
SET "edge.1=-"
SET "edge.3=-"
SET "sixel=?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
SET "letters=&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxy"
SET "one="
SET "two="
SET "three="
FOR /L %%H in (-32, 1, 48) DO (
    SET /A "dots=16 - %%H, dots&=~(dots >> 31), dots-=(dots - 16) & ~(dots - 16 >> 31), dots=65535 << dots & 65535, a=dots & 63, b=dots >> 6 & 63, c=dots >> 12"
    FOR /F "tokens=1-3" %%A in ("!a! !b! !c!") DO (
        SET "one=!one!!sixel:~%%A,1!"
        SET "two=!two!!sixel:~%%B,1!"
        SET "three=!three!!sixel:~%%C,1!"
    )
)

SET "tops=%letters:~0,36%"
SET "middles=%letters:~36,36%"
SET "lows="
SET "letter=72"
FOR /L %%R in (0, 1, 3) DO (
    FOR /L %%S in (-4, 1, 4) DO (
        SET /A "deep=(%%S * %%S - (%%R + 1) * (%%R + 1) - 1 >> 31) + 1"
        IF "!deep!" == "1" (
            FOR %%L in (!letter!) DO (
                SET "lows=!lows!!letters:~%%L,1!"
            )
            SET /A "letter+=1"
        ) else (
            SET "lows=!lows!█"
        )
    )
)

FOR /L %%P in (0, %fall%, 3) DO (
    SET "font="
    FOR %%L in (0 16 32) DO (
        FOR /L %%R in (0, 1, 3) DO (
            FOR /L %%S in (-4, 1, 4) DO (
                SET /A "deep=(%%S * %%S - (%%R + 1) * (%%R + 1) - 1 >> 31) + 1 | 32 - %%L"
                IF !deep! GTR 0 (
                    SET /A "h=(%%R - %%P - (%%S & ~(%%S >> 31))) * 16 + (%%L + 32) * 4 + 2, a=h + %%S >> 2, b=h + %%S * 3 >> 2, c=h + %%S * 5 >> 2, d=h + %%S * 7 >> 2, e=h + %%S * 9 >> 2, f=h + %%S * 11 >> 2, g=h + %%S * 13 >> 2, h=h + %%S * 15 >> 2"
                    FOR /F "tokens=1-8" %%A in ("!a! !b! !c! !d! !e! !f! !g! !h!") DO (
                        SET "font=!font!;!one:~%%A,1!!one:~%%B,1!!one:~%%C,1!!one:~%%D,1!!one:~%%E,1!!one:~%%F,1!!one:~%%G,1!!one:~%%H,1!/!two:~%%A,1!!two:~%%B,1!!two:~%%C,1!!two:~%%D,1!!two:~%%E,1!!two:~%%F,1!!two:~%%G,1!!two:~%%H,1!/!three:~%%A,1!!three:~%%B,1!!three:~%%C,1!!three:~%%D,1!!three:~%%E,1!!three:~%%F,1!!three:~%%G,1!!three:~%%H,1!"
                    )
                )
            )
        )
    )
    SET "font=!font:????????=!"
    SET "font=@!font:~1!"
    SET "edge.%%P=!font:^=^^!"
)
>edges.%id% ECHO !edge.0! !edge.1! !edge.2! !edge.3!
FOR %%V in (font letters sixel one two three edge.0 edge.1 edge.2 edge.3) DO (
    SET "%%V="
)
GOTO :EOF

:MAKE_DROPS <name> <overtones>
FOR /L %%S in (0, 1, 7) DO (
    SET "drops.%1.%%S="
    SET "gap.%%S="
)
SET /A "from=-top / slope - 1, to=top / slope + 1 + 28 * columns / 116"
FOR /L %%N in (%from%, 1, %to%) DO (
    SET "drop=999"
    FOR %%H in (%~2) DO (
        FOR /F "tokens=1,2 delims=." %%A in ("%%H") DO (
            SET /A "far=%%N - %%A * columns / 116, far=(far ^ far >> 31) - (far >> 31), near=far - (far - 3 & ~(far - 3 >> 31)), other=far * slope + near * (4 - slope) + top * %%B / 100 - drop, drop+=other & other >> 31"
        )
    )
    FOR /L %%S in (0, 1, 7) DO (
        SET /A "most=top * (%%S + 1) / 8 + 4"
        IF !drop! LSS !most! (
            IF not defined drops.%1.%%S (
                SET /A "reach.%1.%%S=-%%N"
                SET "gap.%%S="
            )
            SET "drops.%1.%%S=!drops.%1.%%S!!gap.%%S! !drop!"
            SET "gap.%%S="
        ) else (
            SET "gap.%%S=!gap.%%S! !drop!"
        )
    )
)
FOR /L %%S in (0, 1, 7) DO (
    SET "gap.%%S="
)
GOTO :EOF

:MAKE_GRID
SET "axis=%\e%(B%gray%%\e%[%tall%;1H%\e%[K"
SET "scale="
SET /A "third=(rows + 2) / 3, value=0"
FOR /L %%Y in (1, 1, %rows%) DO (
    SET /A "ruled=(%%Y - 1) %% third, y=%%Y + 1"
    SET "mark=   "
    IF "!ruled!" == "0" (
        SET "mark=!value!  "
        SET /A "value-=24"
    )
    SET "scale=!scale!%\e%[!y!;2H!mark:~0,3!"
)
SET "scale=%\e%(B%gray%%scale%%\e%( @"
IF "%left%" == "2" (
    SET "scale="
) else (
    SET "axis=%axis%%\e%[2G-72"
)

SET /A "free=left, node=left, edge=wide + 1"
SET "dashed=%\e%[38;5;#m"
FOR %%F in (50.31.2 200.55.3 500.71.3 1k.83.2 2k.95.2 5k.111.2 10k.123.3) DO (
    FOR /F "tokens=1-3 delims=." %%A in ("%%F") DO (
        SET /A "x=(%%B - 16) * columns / 116 + left, end=x + %%C"
        IF !x! GEQ !free! (
            IF !end! LEQ !edge! (
                SET /A "size=x - node, node=x + 1, free=end + 1"
                FOR %%S in (!size!) DO (
                    SET "dashed=!dashed!!dashes:~0,%%S!%\e%[90m┊%\e%[38;5;#m"
                )
                SET "axis=!axis!%\e%[!x!G%%A"
            )
        )
    )
)
SET /A "size=left + columns - node"
SET "dashed=!dashed!!dashes:~0,%size%!"
SET "axis=%axis%%\e%( @"
GOTO :EOF

:MAKE_SHADES
SET "colours=145abe 1b6fc5 2284cb 2999d2 30aed9 37c3df 3ed8e5 4aebe6 61eeea 78f0ed 8ff3f0 a6f5f4 bdf8f7 d4fafa"
SET "column="
SET /A "lowest=rows - 1, third=(rows + 2) / 3"
FOR /L %%Y in (0, 1, %lowest%) DO (
    SET /A "index=%%Y + 10, shade=(lowest - %%Y) * 13 / rows * 7, ruled=%%Y %% third"
    SET "column=!column!%\e%[38;5;1!index!m█%\e%[B%\e%[D"
    FOR %%S in (!shade!) DO (
        SET "shade.%%Y=#!colours:~%%S,6!"
    )
    SET "grid.%%Y=#0c0c0c"
    IF "!ruled!" == "0" (
        SET "grid.%%Y=#2c2e34"
    )
)

FOR /L %%T in (0, 1, %lowest%) DO (
    SET "shades="
    FOR /L %%Y in (0, 1, %lowest%) DO (
        SET /A "index=%%Y + 10, row=(%%Y + %%T) %% rows"
        FOR %%R in (!row!) DO (
            SET "shades=!shades!;1!index!;!shade.%%R!;!index!;!grid.%%R!"
        )
    )
    >shades.%id%.%%T ECHO !shades:~1!
)

FOR /L %%Y in (0, 1, %lowest%) DO (
    SET "shade.%%Y="
    SET "grid.%%Y="
)
GOTO :EOF

:SET_LEDGER
CALL :SET_TINTS
CALL :SET_SYMBOLS
SET /A "every=(tall + 9) / 12, room=wide - 2, x=wide - 6"
IF %every% LSS 1 (
    SET "every=1"
)
IF %every% GTR 12 (
    SET "every=12"
)
SET /A "slots=every * 12, older=(slots - 1) * 9"

SET "header="
IF %wide% GTR 15 (
    SET "header=%\e%[1;%x%H%\e%[5;38;2;255;40;70mdecode%\e%[0m"
)

SET "band.h=high"
SET "band.l=low "
SET "band.x=kick"
SET "band.s=snar"
SET "band.o=hat "

SET "colours="
SET "index=16"
FOR %%C in (cyan pink gold) DO (
    SET /A "raw.%%C=index, dim.%%C=index + 1, index+=2"
    SET "colours=!colours!;!raw.%%C!;!%%C.0!;!dim.%%C!;!%%C.19!"
)

FOR /L %%I in (0, 1, 7) DO (
    SET "noise.%%I="
    FOR %%W in (4 4 3 3) DO (
        SET /A "symbol=!RANDOM! %% 20"
        FOR %%S in (!symbol!) DO (
            SET "noise.%%I=!noise.%%I!!symbols:~%%S,%%W! "
        )
    )
    SET "noise.%%I=!noise.%%I:~0,17!"
    SET "noise.%%I=!noise.%%I:~0,%room%!"
)

SET "tail=0"
IF %wide% GTR 21 (
    SET /A "tail=wide - 21"
)
IF %tail% GTR 40 (
    SET "tail=40"
)

SET "recent="
FOR /L %%I in (0, 1, 11) DO (
    SET /A "x=every * %%I * 9"
    SET "recent=!recent!^!trail:~!x!,9^!"
)
SET "blank="
FOR /L %%I in (1, 1, %slots%) DO (
    SET "blank=!blank!099 cyan "
)
GOTO :EOF

:LEDGER
<NUL SET /P "=%header%%\e%[3;%tall%r%\e%]4%colours%%\e%\"
SET "trail=%blank%"
SET "number=100000"
SET "first=100001"

FOR /L %%# in (1, 1, %frames%) DO IF defined playing (
    %$clock%
    SET "screen="

    %$notes% (
        SET /A "number+=1, slot=100 + number %% slots, tone=%%B %% 12 * 2, octave=%%B / 12 - 1, hard=1000 + %%C, symbol=!RANDOM! %% 20"
        FOR %%T in (!tone!) DO (
            SET "key=!names:~%%T,2!!octave!"
        )
        IF defined drum.%%A (
            SET "key=---"
        )

        SET "row=!number:~2! !band.%%A! !key! !hard:~1!"
        SET "row.!number!=!row:~0,%room%!"
        SET "born.!number!=!frame!"
        FOR /F "tokens=1-3" %%S in ("!symbol! !tint.%%A! !slot!") DO (
            SET "ink.!number!=%%U !raw.%%T!"
            SET "screen=!screen!%\e%[3;1H%\e%[L%\e%[3;2H%\e%[38;5;%%Um▍%\e%[3;21H%\e%[38;5;!dim.%%T!m%\e%( @!symbols:~%%S,%tail%!%\e%(B"
            SET "trail=%%U %%T !trail:~0,%older%!"
        )
        FOR /F "tokens=1-24" %%A in ("%recent%") DO (
            SET "palette=!palette!;%%A;!%%B.2!;%%C;!%%D.4!;%%E;!%%F.6!;%%G;!%%H.7!;%%I;!%%J.9!;%%K;!%%L.10!;%%M;!%%N.12!;%%O;!%%P.13!;%%Q;!%%R.14!;%%S;!%%T.15!;%%U;!%%V.16!;%%W;!%%X.17!"
        )
    )

    FOR /L %%N in (!first!, 1, !number!) DO (
        SET /A "shown=(frame - born.%%N) * 3, y=3 + number - %%N, noise=frame + %%N & 7"
        IF !y! LEQ %tall% (
            FOR /F "tokens=1-4" %%A in ("!shown! !noise! !ink.%%N!") DO (
                SET "screen=!screen!%\e%[!y!;3H%\e%[38;5;%%Cm!row.%%N:~0,%%A!%\e%[38;5;%%Dm%\e%( @!noise.%%B:~%%A!%\e%(B"
            )
        )
        IF !shown! GTR 17 (
            SET /A "first=%%N + 1"
            SET "row.%%N="
            SET "born.%%N="
            SET "ink.%%N="
        )
    )

    %$show%
)

<NUL SET /P "=%\e%[r"
GOTO :EOF

:SET_CIRCUIT
SET /A "middle=(wide + 1) / 2, center=(tall + 3) / 2, chipX=(wide + 4) / 9, chipY=(tall + 4) / 12, ringX=chipX + 1, ringY=chipY + 1"
SET /A "left=middle - chipX, top=center - chipY, chipWide=chipX * 2 + 1, chipTall=chipY * 2 + 1, places=chipX + 2, piece=(wide + tall * 2) / 28 + 1, length=piece * 7"

CALL :SET_SYMBOLS
CALL :SET_TINTS
CALL :MAKE_FADE purple 130 80 255
SET "tint.l=purple"

SET "folder=..\wires.%wide%x%tall%"
IF not exist "%folder%.txt" (
    CALL :MAKE_WIRES
)
FOR /L %%P in (100, 1, 115) DO (
    FOR /L %%V in (0, 1, 2) DO (
        SET "wire.%%P.%%V="
        IF exist "%folder%.%%P.%%V.txt" (
            SET "wire.%%P.%%V=1"
        )
    )
)
FOR %%C in (cyan pink gold purple) DO (
    FOR /L %%I in (0, 1, 19) DO (
        SET "%%C.%%I="
    )
)

SET "chip=%\e%[48;5;16m"
FOR /L %%Y in (-%ringY%, 1, %ringY%) DO (
    SET /A "y=center + %%Y, x=left - 1, outside=(y - 2 | tall - y | x - 1) >> 31"
    IF "!outside!" == "0" (
        SET "chip=!chip!%\e%[!y!;!x!H!spaces:~0,%chipWide%!  "
    )
)
SET "chip=!chip!%\e%[48;5;17m"
FOR /L %%Y in (-%chipY%, 1, %chipY%) DO (
    SET /A "y=center + %%Y, ink=18 + (%%Y & 1), symbol=!RANDOM! %% 20"
    FOR %%S in (!symbol!) DO (
        SET "chip=!chip!%\e%[!y!;%left%H%\e%[38;5;!ink!m!symbols:~%%S,%chipWide%!"
    )
)

SET "sparks="
SET /A "size=chipX + 33"
FOR /L %%# in (1, 1, 64) DO (
    SET /A "x=1000 + left + !RANDOM! %% places, y=1000 + top + !RANDOM! %% chipTall, ink=18 + (y - center & 1), symbol=!RANDOM! %% 20"
    FOR %%S in (!symbol!) DO (
        SET "sparks=!sparks!%\e%[48;5;17;38;5;!ink!m%\e%[!y:~1!;!x:~1!H!symbols:~%%S,%chipX%!%\e%[49m"
    )
)

FOR /L %%L in (0, 1, 7) DO (
    SET "light.%%L="
    FOR %%P in ("16 12 12 12 0 70 170" "17 8 18 48 0 70 170" "18 190 245 255 255 255 255" "19 0 150 255 255 255 255") DO (
        FOR /F "tokens=1-7" %%A in (%%P) DO (
            SET /A "red=(%%B + (%%E - %%B) * %%L / 7) * 2, green=(%%C + (%%F - %%C) * %%L / 7) * 2, blue=(%%D + (%%G - %%D) * %%L / 7) * 2"
            FOR /F "tokens=1-3" %%X in ("!red! !green! !blue!") DO (
                SET "light.%%L=!light.%%L!;%%A;#!hex:~%%X,2!!hex:~%%Y,2!!hex:~%%Z,2!"
            )
        )
    )
)
GOTO :EOF

:CIRCUIT
SETLOCAL
<NUL SET /P "=%\e%( @!chip!%\e%[49m"
FOR %%V in (chip symbols hex spaces directions names) DO (
    SET "%%V="
)
FOR /L %%P in (100, 1, 115) DO (
    SET "rest.%%P="
)
SET "palette=!light.0!"
SET "light=-1"

FOR /L %%# in (1, 1, %frames%) DO IF defined playing (
    %$clock%
    SET /A "part=100 + (frame & 1), spark=(!RANDOM! & 63) * size"
    FOR %%S in (!spark!) DO (
        SET "screen=!sparks:~%%S,%size%!"
    )

    FOR /L %%P in (!part!, 2, 115) DO IF defined rest.%%P (
        FOR /F "tokens=1* delims=|" %%A in ("!rest.%%P!") DO (
            SET "screen=!screen!%%A"
            SET "rest.%%P=%%B"
        )
    )

    %$notes% (
        SET /A "first=100 + (%%B * 5 & 15), last=first, variant=!RANDOM! %% 3"
        IF "%%A" == "%beat%" (
            SET /A "first=100 + (!RANDOM! & 3), last=115, light=7"
        ) else IF !light! LSS 3 (
            SET "light=3"
        )

        FOR %%V in (!variant!) DO (
            FOR /L %%P in (!first!, 4, !last!) DO IF defined wire.%%P.%%V (
                IF defined rest.%%P (
                    SET "screen=!screen!!clear.%%P!"
                )
                FOR /F "usebackq tokens=1,2* delims=|" %%X in ("%folder%.%%P.%%V.txt") DO IF "%%X" == "%%A" (
                    SET "clear.%%P=%%Y"
                    SET "rest.%%P=%%Z"
                )
            )
        )
    )

    IF !light! GEQ 0 (
        FOR %%L in (!light!) DO (
            SET "palette=!palette!!light.%%L!"
        )
        SET /A "light-=1"
    )

    %$show%
)
<NUL SET /P "=%\e%(B"
GOTO :EOF

:MAKE_WIRES
SETLOCAL
FOR %%V in (hex spaces names start before next limit frames keys frame clock kicks) DO (
    SET "%%V="
)

SET /A "bottom=(tall + 1) * wide - 1"
SET "wall=(next - wide * 2 | bottom - next | next %% wide - 1) >> 31"
SET "corners=DECFFCED"

FOR %%C in (cyan pink gold purple) DO (
    SET "%%C.20=!%%C.19!"
)

FOR /L %%V in (0, 1, 2) DO (
    SET "index=100"
    FOR %%P in (%directions%) DO (
        FOR /F "tokens=1,2" %%A in (%%P) DO (
            CALL :MAKE_WIRE !index! %%V %%A %%B
        )
        SET /A "index+=1"
    )
)

>"%folder%.txt" ECHO(
GOTO :EOF

:MAKE_WIRE <index> <variant> <right> <up>
SET /A "steep=(%3 * %3 - %4 * %4 - 1) >> 31, goX=(%3 * 2 + (!RANDOM! & 2) - 1) >> 31 | 1, goY=(-1 - %4 * 2 + (!RANDOM! & 2)) >> 31 | 1"
IF "%steep%" == "0" (
    SET "aside=%4"
    SET /A "flat=1, x=middle + goX * ringX, y=center - %4 * chipY / 383, step=goX, side=goY * wide"
) else (
    SET "aside=%3"
    SET /A "flat=0, x=middle + %3 * chipX / 700, y=center + goY * ringY, step=goY * wide, side=goX"
)
SET /A "cell=y * wide + x, next=cell, stop=%wall%, straight=((4 - %aside:-=% / 350 + flat) * piece + 1) / 2, corner=(goX + goY * 2 + 3) / 2 * 2, last=corner + 1"
SET /A "stop|=taken.%cell% * (taken.%cell% - %1), next=cell + step, stop|=%wall%"
SET /A "stop|=taken.%next% * (taken.%next% - %1)"
IF not "%stop%" == "0" (
    GOTO :EOF
)

SET "over="
IF "%goX%" == "-1" (
    SET "over=%\e%[2D"
)
SET "down=%\e%[D%\e%[B"
IF "%goY%" == "-1" (
    SET "down=%\e%[D%\e%[A"
)
SET "same.0=B%down%"
SET "same.1=A%over%"
SET "bend.0=!corners:~%corner%,1!%over%"
SET "bend.1=!corners:~%last%,1!%down%"
SET "gap.0= %down%"
SET "gap.1= %over%"

SET "wire=%\e%[48;5;16m%\e%[%y%;%x%H!same.%flat%:~0,1!%\e%[49m"
SET "clear=%\e%[48;5;16m%\e%[%y%;%x%H %\e%[49m!gap.%flat%:~1!"
SET "taken.%cell%=%1"
SET "cell=%next%"

FOR /L %%N in (1, 1, 7) DO IF "!stop!" == "0" (
    SET /A "x=cell %% wide, y=cell / wide"
    SET "wire=!wire!%\e%[!y!;!x!H %\e%[!y!;!x!H"

    FOR /L %%M in (1, 1, %piece%) DO IF "!stop!" == "0" (
        SET "taken.!cell!=%1"
        SET /A "next=cell + step, straight-=1"
        FOR %%C in (taken.!next!) DO (
            SET /A "stop=%wall% | %%C * (%%C - %1), blocked=stop | straight - 1 >> 31"
        )

        IF not "!blocked!" == "0" (
            SET /A "next=cell + side"
            FOR %%C in (taken.!next!) DO (
                SET /A "blocked=%wall% | %%C * (%%C - %1)"
            )
        ) else (
            SET "blocked=1"
        )

        FOR %%F in (!flat!) DO (
            IF "!blocked!" == "0" (
                SET "wire=!wire!!bend.%%F!"
                SET /A "stop=0, flat=1 - flat, swap=step, step=side, side=swap, straight=((!RANDOM! %% (flat + 2) + flat + 1) * piece + 1) / 2"
            ) else (
                SET "wire=!wire!!same.%%F!"
            )
        )
        FOR %%F in (!flat!) DO (
            SET "clear=!clear!!gap.%%F!"
        )
        IF "!stop!" == "0" (
            SET /A "cell+=step"
        )
    )
)

IF "!stop!" == "0" (
    SET "taken.!cell!=%1"
    SET "clear=!clear! "
)
SET /A "x=cell %% wide, y=cell / wide"
SET "wire=!wire!%\e%[!y!;!x!H %\e%[!y!;!x!H %\e%[!y!;!x!H %\e%[!y!;!x!H"
FOR /L %%N in (1, 1, 20) DO (
    SET "token.%%N="
)
SET "number=0"
FOR %%W in ("!wire: =" "!") DO (
    SET /A "number+=1, symbol=!RANDOM! %% 20"
    FOR /F "tokens=1,2" %%N in ("!number! !symbol!") DO (
        SET "token.%%N=%\e%[38;5;%1m%%~W!symbols:~%%O,1!"
    )
)

>wires.%id% (
    FOR %%L in (h l x s o) DO (
        SET "rest="
        FOR %%C in (!tint.%%L!) DO (
            FOR /L %%N in (1, 1, 20) DO (
                SET "rest=!rest!|%\e%]4;%1;!%%C.%%N!%\e%\!token.%%N!"
            )
        )
        ECHO %%L^|!clear!!rest!^|!clear!
    )
)
MOVE /Y wires.%id% "%folder%.%1.%2.txt" >NUL
GOTO :EOF

:SET_HISTORY
SET /A "right=wide - 1, room=right - 7, step=(tall - 1) / 6"
IF %step% LSS 1 (
    SET "step=1"
)

SET "sixel=?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
SET "font="
FOR %%M in ("16 16 1" "16 0 1" "8 8 2") DO (
    FOR /F "tokens=1-3" %%A in (%%M) DO (
        FOR /L %%N in (1, 1, %%A) DO (
            SET /A "up=%%B - %%N, up&=~(up >> 31), dots=65535 >> 16 - %%N * %%C << up, a=dots & 63, b=dots >> 6 & 63, c=dots >> 12"
            SET "font=!font!;"
            FOR %%V in (!a! !b! !c!) DO (
                SET "dot=!sixel:~%%V,1!"
                SET "font=!font!?!dot!!dot!!dot!!dot!!dot!/"
            )
        )
    )
)
<NUL SET /P "=%\e%P1;16;1;8;0;2;16;0{ @!font:~1!%\e%\"

SET "glyphs=0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVW"
FOR /L %%H in (0, 1, 15) DO (
    SET /A "size=step * 8 * %%H / 15, size-=size - 1 >> 31"
    SET "bar.%%H="
    FOR /L %%R in (1, 1, %step%) DO (
        SET /A "from=step * 8 - %%R * 16 + 16 - size, to=from + size * 2, from&=~(from >> 31), to-=(to - 16) & ~(to - 16 >> 31), glyph=to - from - 1"
        SET "cell= "
        IF !glyph! GEQ 0 (
            IF "!from!" == "0" (
                SET /A "glyph+=16"
            ) else IF !to! LSS 16 (
                SET /A "glyph=31 + (to - from) / 2"
            )
            FOR %%G in (!glyph!) DO (
                SET "cell=!glyphs:~%%G,1!"
            )
        )
        SET "bar.%%H=!bar.%%H!%\e%[D%\e%[B!cell!"
    )
    SET "bar.%%H=!bar.%%H:~6!"
)

SET "labels="
SET "colours="
SET "levels="
SET "heights="
SET "bars="
SET "darker="
SET "index=16"
SET "bottom=1"
FOR %%M in ("h lead 150 230 255 A" "l bass 110 190 255 B" "x kick 90 150 255 C" "s snare 100 110 255 D" "o hat 130 80 255 E" "a all 190 70 255 F") DO (
    FOR /F "tokens=1-6" %%A in (%%M) DO (
        SET /A "top=bottom + 1, bottom+=step"
        IF !bottom! LEQ %tall% (
            SET "labels=!labels!%\e%[!bottom!;2H%gray%%%B"
            SET "levels=!levels!, height.%%A=level.%%A * 15 / 127, level.%%A=level.%%A * 7 / 8"
            SET "heights=!heights! ^!height.%%A^!"
            SET "bars=!bars!%\e%[!top!;%right%H%\e%[38;5;!index!m^!bar.%%%%F^!"
        )

        FOR %%S in ("-100 0" "100 -1" "78 3" "55 2" "35 1") DO (
            FOR /F "tokens=1,2" %%P in (%%S) DO (
                SET "colours=!colours!;!index!;#"
                SET /A "x=7 + room * %%Q / 4"
                IF "%%Q" == "-1" (
                    SET /A "x=right - 1"
                )
                IF not "%%Q" == "0" IF !bottom! LEQ %tall% (
                    SET "darker=!darker!%\e%[!top!;!x!;!bottom!;!x!;38;5;!index!$r"
                )

                FOR %%V in (%%C %%D %%E) DO (
                    SET /A "value=12 + (%%V - 12) * %%P / 100"
                    IF "%%P" == "-100" (
                        SET /A "value=%%V + (255 - %%V) * 6 / 10"
                    )
                    SET /A "value*=2"
                    FOR %%W in (!value!) DO (
                        SET "colours=!colours!!hex:~%%W,2!"
                    )
                )
                SET /A "index+=1"
            )
        )
    )
)
GOTO :EOF

:HISTORY
<NUL SET /P "=%labels%%\e%]4%colours%%\e%\%\e%[2;%tall%r%\e%[2*x%\e%( @"
FOR %%M in (h l x s o a) DO (
    SET "level.%%M=0"
)

FOR /L %%# in (1, 1, %frames%) DO IF defined playing (
    %$clock%

    %$notes% (
        SET /A "level.%%A=%%C, level.a+=(127 - level.a) / 3"
    )

    SET "screen="
    SET /A "part=frame & 1"
    IF "!part!" == "0" (
        SET /A "%levels:~2%"
        FOR /F "tokens=1-6" %%A in ("%heights%") DO (
            SET "screen=%\e%[2;8H%\e%['~%darker%%bars%"
        )
    )

    %$show%
)
<NUL SET /P "=%\e%(B%\e%[*x%\e%[r"
GOTO :EOF

:SET_PANE
FOR /F "usebackq tokens=1,2 delims==" %%A in (info.txt) DO (
    SET "%%A=%%B"
)
SET /A "limit=clock + 1000, frames=clock / 2, keys=high - low + 1, frame=0"

SET "beat=x"
IF not defined kicks (
    SET "beat=l"
)
FOR %%D in (x s o) DO (
    SET "drum.%%D=1"
)

SET "hex="
FOR %%A in (0 1 2 3 4 5 6 7 8 9 a b c d e f) DO (
    FOR %%B in (0 1 2 3 4 5 6 7 8 9 a b c d e f) DO (
        SET "hex=!hex!%%A%%B"
    )
)

SET "names=c-c#d-d#e-f-f#g-g#a-a#b-"
SET "directions="0 1000" "383 924" "707 707" "924 383" "1000 0" "924 -383" "707 -707" "383 -924" "0 -1000" "-383 -924" "-707 -707" "-924 -383" "-1000 0" "-924 383" "-707 707" "-383 924""
SET "spaces=          "
FOR /L %%# in (1, 1, 5) DO (
    SET "spaces=!spaces!!spaces!"
)
GOTO :EOF

:OPEN_THREADS
<NUL SET /P "=%\e%[?1049h%\e%[?25l"
>ready.%id% ECHO(
FOR /L %%I in (0, 1, %last%) DO (
    CALL :WAIT_FOR ready.%%I
)
PATHPING 127.0.0.1 -n -q 1 -p 250 >NUL

START /B "" CMD /D /C .\pane.bat PULSE %id%
IF "%id%" == "0" (
    FOR %%F in (sound.*) DO (
        START /B "" CSCRIPT //NOLOGO pane.bat?.wsf //JOB:Player %%F %last% %volume% %delay%
    )
)
GOTO :EOF

:PULSE <id>
SETLOCAL ENABLEDELAYEDEXPANSION
CALL :PRELUDE
SET "id=%2"

:NEXT_PULSE
PING -n 2 127.0.0.1 >NUL
SET /A "missed+=1"
IF exist alive.%id% (
    DEL alive.%id%
    SET "missed=0"
)
IF !missed! GTR 2 (
    <NUL SET /P "=%\e%[5n"
    SET "missed=0"
)

CALL :GET_SIZE
SET "measured="
IF exist measured.%id% (
    <measured.%id% SET /P "measured="
)
IF defined measured (
    IF not "!tall! !wide!" == "!measured!" (
        >size.%id% ECHO(
        <NUL SET /P "=%\e%[5n"
    )
)

GOTO :NEXT_PULSE

:SET_OPTIONS
SET "panes=city roll cycle meter scope iso orbit spectrum ledger circuit history"
SET "layout=/C:36 /R:64 city /R ledger:43 circuit /C /R:26 scope:40 spectrum iso:24 /R:34 roll /R orbit:32 cycle:36 history"
SET "chosen="

SET "song="
SET "sound="
SET "size=150x42"
SET "volume=50"
SET "delay=0"
SET "option="
GOTO :EOF

:READ_ARGUMENT
IF defined option (
    SET "%option%=%argument%"
    SET "option="
    EXIT /B 0
)
FOR %%O in (sound size volume delay) DO (
    IF /I "%argument%" == "/%%O" (
        SET "option=%%O"
        EXIT /B 0
    )
)

FOR /F "tokens=1,2 delims=:" %%A in ("%argument%") DO (
    FOR %%P in (/C /R %panes%) DO (
        IF /I "%%A" == "%%P" (
            SET "chosen=%chosen% %%P:%%B"
            EXIT /B 0
        )
    )
)

IF exist "%argument%" (
    IF not defined song (
        FOR %%S in ("%argument%") DO (
            SET "song=%%~fS"
        )
        EXIT /B 0
    )
)
ECHO I don't know what "%argument%" is
EXIT /B 1

:SET_FOLDER
FOR %%S in ("%song%") DO (
    SET "title=%%~nS"
    FOR /F "tokens=1-6 delims=/:.- " %%A in ("%%~tS") DO (
        SET "files=%TEMP%\visualizer\%%~zS-%%A%%B%%C%%D%%E%%F"
    )
)
FOR %%F in ("%sound%") DO (
    SET "type=%%~xF"
)

MD "%files%" 2>NUL
FOR %%F in (start.txt ready size alive measured set sound) DO (
    DEL "%files%\%%F" "%files%\%%F.*" 2>NUL
)
COPY "%song%" "%files%\song.mid" >NUL
COPY "%sound%" "%files%\sound%type%" >NUL
COPY "%~f0" "%files%\pane.bat" >NUL
CD /D "%files%"
GOTO :EOF

:READ_SONG
SETLOCAL
CALL :CLEAR_VARIABLES

CERTUTIL -f -encodehex song.mid bytes.txt 4 >NUL
<bytes.txt SET /P "bytes="
SET "bytes=!bytes: =!"
IF not "!bytes:~0,8!" == "4d546864" (
    ECHO This is not a MIDI file
    EXIT /B 1
)

SET /A "division=0x!bytes:~24,4!"
DEL track.* 2>NUL
CMD /D /C .\pane.bat TRACKS 2>&1 | FINDSTR "^"
TYPE track.* 2>NUL | SORT >sorted.txt

CALL :MAKE_NOTES
GOTO :EOF

:TRACKS
SETLOCAL ENABLEDELAYEDEXPANSION
SET /A "at=14, number=100"

:NEXT_TRACK
SET /A "line=at / 16, place=at %% 16 * 2"
SET "bytes="
SET "skip="
IF %line% GTR 0 (
    SET "skip=skip=%line% "
)

FOR /F "usebackq %skip%delims=" %%L in (bytes.txt) DO (
    SET "bytes=!bytes!%%L"
    IF not "!bytes:~52,1!" == "" (
        GOTO :TRACK_FOUND
    )
)

:TRACK_FOUND
IF not defined bytes (
    GOTO :EOF
)

SET "bytes=!bytes: =!"
SET "bytes=!bytes:~%place%,16!."
IF "!bytes:~16,1!" == "" (
    GOTO :EOF
)

SET /A "at+=8, number+=1"
IF "!bytes:~0,8!" == "4d54726b" (
    START /B "" CMD /D /C .\pane.bat TRACK %at% >track.%number%
)

SET /A "at+=0x!bytes:~8,8!"

GOTO :NEXT_TRACK

:TRACK <start>
SETLOCAL ENABLEDELAYEDEXPANSION
SET /A "line=%2 / 16, skip=%2 %% 16, tick=0, delta=0"
SET "from="
IF %line% GTR 0 (
    SET "from=skip=%line% "
)

SET "state=skip"
IF "%skip%" == "0" (
    SET "state=delta"
)
FOR /F "usebackq %from%tokens=*" %%L in (bytes.txt) DO (
    FOR %%B in (%%L) DO (
        IF "!state!" == "delta" (
            IF 0x%%B LSS 128 (
                SET /A "tick+=delta + 0x%%B, delta=0"
                SET "state=event"
            ) else (
                SET /A "delta=(delta + 0x%%B - 128) << 7"
            )
        ) else IF "!state!" == "event" (
            IF 0x%%B LSS 128 (
                SET "key=%%B"
                SET "state=second"
                IF 0x!status! GEQ 192 (
                    IF 0x!status! LSS 224 (
                        SET "state=delta"
                    )
                )
            ) else IF "%%B" == "ff" (
                SET "state=type"
            ) else IF 0x%%B GEQ 240 (
                SET "type="
                SET "length=0"
                SET "state=length"
            ) else (
                SET "status=%%B"
            )
        ) else IF "!state!" == "second" (
            SET "state=delta"
            IF 0x!status! LSS 160 (
                FOR %%N in (!status:~1!.!key!) DO (
                    IF defined on.%%N (
                        FOR /F "tokens=1,2" %%S in ("!on.%%N!") DO (
                            SET /A "order=100000000 + %%S, long=tick - %%S"
                            ECHO !order! N !status:~1! 0x!key! 0x%%T !long!
                        )
                        SET "on.%%N="
                    )

                    IF 0x!status! GEQ 144 (
                        IF not "%%B" == "00" (
                            SET "on.%%N=!tick! %%B"
                        )
                    )
                )
            )
        ) else IF "!state!" == "skip" (
            SET /A "skip-=1"
            IF "!skip!" == "0" (
                SET "state=delta"
            )
        ) else IF "!state!" == "type" (
            SET "type=%%B"
            SET "length=0"
            SET "state=length"
        ) else IF "!state!" == "length" (
            SET /A "length=length << 7 | 0x%%B & 127"
            IF 0x%%B LSS 128 (
                SET "skip=!length!"
                SET "state=skip"
                IF "!length!" == "0" (
                    SET "state=delta"
                )

                IF "!type!" == "51" (
                    SET "data=0x"
                    SET "state=tempo"
                )
                IF "!type!" == "58" (
                    SET "data="
                    SET "state=beat"
                )
                IF "!type!" == "2f" (
                    >&2 <NUL SET /P "=■ "
                    GOTO :EOF
                )
            )
        ) else (
            SET "data=!data!%%B"
            SET /A "length-=1, order=100000000 + tick"
            IF "!length!" == "0" (
                IF "!state!" == "tempo" (
                    ECHO !order! A !data!
                ) else (
                    ECHO !order! B 0x!data:~0,2! 0x!data:~2,2!
                )
                SET "state=delta"
            )
        )
    )
)
GOTO :EOF

:MAKE_NOTES
SET /A "tempo=500000, micro=0, clock=0, last=100000000, bar=1, barStart=last, barTicks=division * 4, written=-1, high=0, low=127"
IF !division! GTR 32767 (
    SET /A "division=(256 - (division >> 8)) * (division & 255) / 2, barTicks=division * 4, locked=1"
)
SET /A "per=tempo / division, rest=tempo %% division"

FOR %%K in (23 24 29 2b 2d 2f 30 32) DO (
    SET "drum.0x%%K=x"
)
FOR %%K in (25 26 27 28) DO (
    SET "drum.0x%%K=s"
)

SET "line="
>notes.txt (
    FOR /F "usebackq tokens=1-6" %%A in (sorted.txt) DO (
        SET /A "step=%%A - last, last=%%A, micro+=step * per + step * rest / division, clock+=micro / 10000, micro%%=10000"

        IF "%%B" == "N" (
            SET /A "key=%%D, hard=%%E, long=%%F * per / 10000 + 1"
            IF "%%C" == "9" (
                SET "lane=o"
                IF defined drum.%%D (
                    SET "lane=!drum.%%D!"
                )
                IF "!lane!" == "x" (
                    SET "kicks=1"
                )
            ) else (
                SET "lane=h"
                IF !key! LSS 48 (
                    SET "lane=l"
                )
                IF !key! GTR !high! (
                    SET "high=!key!"
                )
                IF !key! LSS !low! (
                    SET "low=!key!"
                )
            )

            IF not "!clock!" == "!written!" (
                IF defined line (
                    ECHO !line!
                )
                SET /A "written=clock, bars=(last - barStart) / barTicks, barStart+=bars * barTicks, bar+=bars, place=(last - barStart) * 16 / barTicks"
                SET "line=!clock! !bar! !place!"
            )
            IF "!line:~900,1!" == "" (
                SET "line=!line! !lane!.!key!.!hard!.!long!"
            )
        ) else IF "%%B" == "B" (
            SET /A "bars=(last - barStart + barTicks - 1) / barTicks, bar+=bars, barStart=last, barTicks=(division * 4 * %%C) >> %%D"
        ) else IF not defined locked (
            SET /A "tempo=%%C, per=tempo / division, rest=tempo %% division"
        )
    )

    IF defined line (
        ECHO !line!
    )
    ECHO 99999999 !bar! !place!
)

IF not defined line (
    ECHO There are no notes in this file
    EXIT /B 1
)

>info.txt (
    FOR %%V in (low high kicks clock) DO (
        ECHO %%V=!%%V!
    )
)
GOTO :EOF

:MAKE_LAYOUT
SET "count.=0"
SET "last=-1"

FOR %%W in (!layout!) DO (
    FOR /F "tokens=1,2 delims=:" %%A in ("%%W") DO (
        IF "!count.!" == "0" (
            IF /I not "%%A" == "/C" (
                CALL :ADD_CHILD "" ""
            )
        )

        IF /I "%%A" == "/C" (
            CALL :ADD_CHILD "" "%%B"
        ) else IF /I "%%A" == "/R" (
            CALL :ADD_CHILD "!column!" "%%B"
        ) else (
            FOR %%C in ("!column!") DO (
                IF "!count.%%~C!" == "0" (
                    CALL :ADD_CHILD "!column!" ""
                )
            )

            CALL :ADD_CHILD "!row!" "%%B"
            SET "name.!child!=%%A"
            SET /A "last+=1"
        )
    )
)
GOTO :EOF

:ADD_CHILD <node> <size>
SET /A "count.%~1+=1"
SET "child=%~1!count.%~1!"
SET "size.!child!=%~2"
SET "count.!child!.=0"

FOR /F "tokens=1-3 delims=." %%A in ("!child!") DO (
    IF "%%B" == "" (
        SET "column=%%A."
    ) else IF "%%C" == "" (
        SET "row=%%A.%%B."
    )
)
GOTO :EOF

:OPEN_PANES
SET "window=visualizer%RANDOM%"
SET "opened=0"

wt -w %window% --size %size:x=,% --title "!title:;= !" -d . cmd /d /c .\pane.bat PANE !name.1.1.1! 0 !last! %volume% %delay%
CALL :WAIT_FOR ready.0

CALL :SPLIT_PANE "" 0 V
wt -w %window% focus-pane -t 0
GOTO :EOF

:SPLIT_PANE <node> <id> <direction>
IF "!count.%~1!" == "0" (
    GOTO :EOF
)

SET /A "left=100, open=0"
FOR /L %%K in (1, 1, !count.%~1!) DO (
    IF defined size.%~1%%K (
        SET /A "left-=!size.%~1%%K!"
    ) else (
        SET /A "open+=1"
    )
)

SET "id.%~11=%~2"
SET "rest=100"
FOR /L %%K in (1, 1, !count.%~1!) DO (
    IF not defined size.%~1%%K (
        SET /A "size.%~1%%K=left / open"
    )

    IF %%K GTR 1 (
        SET /A "share=rest * 100 / before"
        IF !share! LSS 5 (
            SET "share=5"
        )
        IF !share! GTR 95 (
            SET "share=95"
        )
        SET /A "share+=100"

        SET "from=%~2"
        IF %%K GTR 2 (
            SET "from=!opened!"
        )

        SET /A "opened+=1"
        SET "id.%~1%%K=!opened!"
        FOR %%N in (!name.%~1%%K! !name.%~1%%K.1! !name.%~1%%K.1.1!) DO (
            wt -w %window% focus-pane -t !from! ; split-pane -%~3 -s .!share:~1! -d . cmd /d /c .\pane.bat PANE %%N !opened! !last! %volume% %delay%
            CALL :WAIT_FOR ready.!opened!
        )
    )

    SET /A "before=rest, rest-=!size.%~1%%K!"
)

FOR /L %%K in (1, 1, !count.%~1!) DO (
    IF defined count.%~1%%K. (
        IF "%~3" == "V" (
            CALL :SPLIT_PANE "%~1%%K." !id.%~1%%K! H
        ) else (
            CALL :SPLIT_PANE "%~1%%K." !id.%~1%%K! V
        )
    )
)
GOTO :EOF

:WAIT_FOR <file>
IF not exist %1 (
    PATHPING 127.0.0.1 -n -q 1 -p 50 >NUL
    GOTO :WAIT_FOR
)
GOTO :EOF

:GET_START
SET /A "start=0, before=0, next=0"
SET "notes="
<start.txt SET /P "start="
%$clock%
SET "playing=1"
GOTO :EOF

:GET_SIZE
SET "size="
FOR /F "tokens=2 delims=:" %%A in ('MODE CON') DO (
    SET "size=!size!%%A"
)
FOR /F "tokens=1,2" %%A in ("!size!") DO (
    SET /A "tall=%%A, wide=%%B"
)
GOTO :EOF

:SET_TINTS
CALL :MAKE_FADE cyan 0 200 255
CALL :MAKE_FADE pink 255 0 150
CALL :MAKE_FADE gold 255 190 0

SET /A "first.cyan=16, first.pink=80, first.gold=144"

SET "tint.h=cyan"
SET "tint.l=pink"
SET "tint.x=pink"
SET "tint.s=gold"
SET "tint.o=gold"
GOTO :EOF

:SET_SYMBOLS
SET "font=/EEEEEEEE/;???~~/???~~/???NN;/???}}EEE/???NN;/EEE}}/???NN;???~~/???FFEEE/;???~~/EEEFF/;?EEee}}/?__^^@@/?FF"
SET "font=!font!;?}}__}}/?@@``^^/???@@;?EE}}__/?WW^^@@/?EEEE;?}}WWww/?~~__``/?@@@@@@;?____}}/?^^@@~~/?????FF;?eeeeee/?@@xx^^/?EE@@;?eeWWee/?XXwwXX/???FF;?WW}}WW/???^^WW/?EE;?}}EE__/?FFEE~~/???EEFF;?}}??ww/?~~EE@@/?FFEEEE;?__}}EE/?XXxx/???FFEE"
SET "font=!font!;?]]EE}}/???eeFF/???@@;?}}__/?@@^^ww/?EE??FF;?__ee__/?~~@@^^/?FF;?EE__}}/?__~~@@/?@@@@;?EE]]WW/?}}EEee/?@@??FF;?WWWW}}/?ww??xx/?FFEE@@;?]]??]]/?EE}}__/???@@@@;?EE}}EE/?EE^^EE/???EE;?EEWW__/?wwEEXX/?FFEE"
SET "symbols=GHIJKLMNOPQRSTUVWXYZ"
SET "symbols=!symbols!!symbols!!symbols!"
<NUL SET /P "=%\e%P1;33;1;8;0;2;16;0{ @!font!%\e%\"
SET "font="
GOTO :EOF

:MAKE_FADE <name> <red> <green> <blue>
FOR /L %%L in (0, 1, 19) DO (
    SET /A "bright=(20 - %%L) * (20 - %%L) * 82 / 400 + 18, white=(3 - %%L) * 70"
    IF !white! LSS 0 (
        SET "white=0"
    )

    SET /A "red=%2 * bright / 100 + white, green=%3 * bright / 100 + white, blue=%4 * bright / 100 + white"
    FOR %%C in (red green blue) DO (
        IF !%%C! GTR 255 (
            SET "%%C=255"
        )
    )

    SET /A "red*=2, green*=2, blue*=2"
    FOR /F "tokens=1-3" %%X in ("!red! !green! !blue!") DO (
        SET "%1.%%L=#!hex:~%%X,2!!hex:~%%Y,2!!hex:~%%Z,2!"
    )
)
GOTO :EOF

:CLEAR_VARIABLES <keep>...
SET "PATH=%SystemRoot%\System32"
FOR /F "delims==" %%V in ('SET') DO (
    SET "clear=1"
    FOR %%K in (\e PATH PATHEXT COMSPEC SYSTEMROOT %*) DO (
        IF /I "%%V" == "%%K" (
            SET "clear="
        )
    )
    IF defined clear (
        SET "%%V="
    )
)
GOTO :EOF

:MACROS
SET "gray=%\e%[38;5;245m"
(SET \n=^^^

)

SET $clock=(%\n%
    FOR /F "tokens=1-4 delims=:., " %%H in ("!TIME!") DO (%\n%
        SET /A "now=(((%%H * 60 + 1%%I) * 60 + 1%%J) * 100 + 1%%K - 610100 - start + 8640000) %% 8640000, frame+=1, check=frame & 31, back=now - before + 100, before=now"%\n%
    )%\n%
    IF !back! LSS 0 (%\n%
        SET "playing="%\n%
    )%\n%
    IF "!check!" == "0" (%\n%
        ^<start.txt SET /P "start="%\n%
        ^>alive.!id! ECHO(%\n%
        IF exist size.!id! (%\n%
            SET "playing="%\n%
        )%\n%
    )%\n%
)

SET $notes=FOR /L %%L in (1, 1, 6) DO IF !next! LEQ !now! FOR %%N in (!notes! .) DO IF "%%N" == "." (%\n%
    ^<^&3 SET /P "line="%\n%
    FOR /F "tokens=1-3*" %%A in ("!line!") DO (%\n%
        SET "next=%%A"%\n%
        SET "bar=%%B"%\n%
        SET "place=%%C"%\n%
        SET "notes=%%D"%\n%
    )%\n%
) else FOR /F "tokens=1-4 delims=." %%A in ("%%N") DO

SET $part=IF not "!screen:~5000,1!" == "" (%\n%
    ^<NUL SET /P "=!screen!"%\n%
    SET "screen="%\n%
)

SET $show=(%\n%
    IF defined palette (%\n%
        SET "screen=%\e%]4!palette!%\e%\!screen!"%\n%
        SET "palette="%\n%
    )%\n%
    ^<NUL SET /P "=%\e%[?2026h!screen!%\e%[?2026l%\e%[0;1;1,~%\e%[5n"%\n%
    PAUSE ^>NUL%\n%
)
GOTO :EOF

:PRELUDE
CHCP 65001 >NUL
FOR /F %%E in ('ECHO PROMPT $E^| CMD') DO (
    SET "\e=%%E"
)
GOTO :EOF

----- Begin wsf script --->
<package>
  <job id="Player">
    <script language="JScript">
        var player = new ActiveXObject("WMPlayer.OCX.7");
        var files = new ActiveXObject("Scripting.FileSystemObject");
        var old = -1000;

        for (var pane = 0, tries = 0; pane <= WScript.Arguments(1) && tries < 400; tries++) {
            if (files.FileExists("set." + pane)) {
                pane++;
            } else {
                WScript.Sleep(50);
            }
        }

        player.settings.volume = WScript.Arguments(2);
        player.settings.setMode("loop", true);
        player.URL = files.GetAbsolutePathName(WScript.Arguments(0));
        player.controls.play();

        while (true) {
            if (player.playState == 3) {
                var time = new Date();
                var clock = ((time.getHours() * 60 + time.getMinutes()) * 60 + time.getSeconds()) * 100 + time.getMilliseconds() / 10;
                var start = Math.round(clock - player.controls.currentPosition * 100 + Number(WScript.Arguments(3)) + 8640000) % 8640000;
                if (Math.abs(start - old) > 2) {
                    try {
                        var file = files.OpenTextFile("start.txt", 2, true);
                        file.WriteLine(start);
                        file.Close();
                        old = start;
                    } catch (error) {}
                }
            }
            WScript.Sleep(50);
        }
    </script>
  </job>
</package>
