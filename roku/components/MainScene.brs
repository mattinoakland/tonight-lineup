' Two tabs: Browse (view 4) and Tonight List (view 0).
' Browse is rows of posters built from the other views: 0 your shows, 1 Discover, 2 coming up, 3 each app.
' In Browse, OK adds the highlighted show to the Tonight List (or takes it off); Play opens it in its app.
sub init()
    m.list = m.top.findNode("list")
    m.subLabel = m.top.findNode("sub")
    m.empty = m.top.findNode("empty")
    m.toast = m.top.findNode("toast")
    m.toastBg = m.top.findNode("toastBg")
    m.details = m.top.findNode("details")
    m.dTitle = m.top.findNode("dTitle")
    m.dBlurb = m.top.findNode("dBlurb")
    m.tabLine = m.top.findNode("tabLine")
    m.tabsGroup = m.top.findNode("tabs")
    m.tabs = [m.top.findNode("tab0"), m.top.findNode("tab1")]
    m.tabViews = [4, 0]    ' which view each tab shows
    m.tab = 0
    m.forBrowse = false    ' building Browse's rows: keep shows you've added in every row, with a check
    m.browse = m.top.findNode("browse")
    m.rows = m.top.findNode("rows")
    m.heroArt = m.top.findNode("heroArt")
    m.hTitle = m.top.findNode("hTitle")
    m.hStatus = m.top.findNode("hStatus")
    m.hMeta = m.top.findNode("hMeta")
    m.hBlurb = m.top.findNode("hBlurb")
    m.hTitle.font = mkFont("font:BoldSystemFontFile", 64)
    m.hStatus.font = mkFont("font:BoldSystemFontFile", 32)
    m.hMeta.font = mkFont("font:SystemFontFile", 30)
    m.hBlurb.font = mkFont("font:SystemFontFile", 30)
    m.rows.rowLabelFont = mkFont("font:BoldSystemFontFile", 32)
    m.rowNodes = []        ' Browse: rowNodes[row][col] = the poster's content node
    m.browsePos = [0, 0]
    m.rowTitles = []
    m.keepShow = invalid   ' after Play: { row, id } so focus stays on that poster even if rows shift
    m.rows.observeField("rowItemFocused", "onPosterFocused")
    m.rows.observeField("rowItemSelected", "onPosterSelected")
    m.top.findNode("heading").font = mkFont("font:BoldSystemFontFile", 60)
    m.clock = m.top.findNode("clock")
    m.clock.font = mkFont("font:SystemFontFile", 36)
    m.dayNum = -1
    m.clockTimer = CreateObject("roSGNode", "Timer")
    m.clockTimer.repeat = true
    m.clockTimer.duration = 20
    m.clockTimer.observeField("fire", "onClock")
    m.clockTimer.control = "start"
    onClock()
    for each t in m.tabs
        t.font = mkFont("font:BoldSystemFontFile", 40)
    end for
    m.subLabel.font = mkFont("font:SystemFontFile", 30)
    m.dTitle.font = mkFont("font:BoldSystemFontFile", 34)
    m.dBlurb.font = mkFont("font:SystemFontFile", 30)
    m.top.backgroundURI = ""
    m.top.backgroundColor = "0x121212FF"

    m.view = m.tabViews[m.tab]
    m.data = invalid
    m.flat = []
    m.lastFocus = 0
    m.keepIndex = -1
    m.col = 0              ' 0 = the show (OK opens it), 1 = the row's button
    m.btnNode = invalid
    m.inTabs = true
    m.settling = false
    m.sending = false
    m.sendAgain = false
    m.warnedNoToken = false
    m.reg = CreateObject("roRegistrySection", "lineup")
    m.marks = loadMarks()  ' id -> { id, act: "watch"|"unwatch", at, sent }
    m.seen = {}            ' id -> { k: epKey, d: day number } from when you marked it Watched (kept on this TV)
    t = m.reg.Read("seen")
    if t <> "" then
        d = ParseJson(t)
        if d <> invalid then
            for each id in d
                v = d[id]
                if type(v) = "roAssociativeArray" then
                    m.seen[id] = v
                else
                    m.seen[id] = { k: str0(v), d: todayNum() }   ' older format: no date, treat as marked today
                end if
            end for
        end if
    end if
    m.menu = m.top.findNode("menu")
    m.menuTitle = m.top.findNode("menuTitle")
    m.menuBg = m.top.findNode("menuBg")
    m.menuActions = []
    m.menuList = m.top.findNode("menuList")
    m.menuTitle.font = mkFont("font:BoldSystemFontFile", 40)
    m.menuList.font = mkFont("font:SystemFontFile", 36)
    m.menuList.focusedFont = mkFont("font:BoldSystemFontFile", 36)
    m.menuList.observeField("itemSelected", "onMenuSelected")
    m.menuNode = invalid

    m.list.observeField("itemFocused", "onItemFocused")
    m.list.observeField("itemSelected", "onSelect")
    m.toastTimer = CreateObject("roSGNode", "Timer")
    m.toastTimer.duration = 3
    m.toastTimer.observeField("fire", "hideToast")
    m.settleTimer = CreateObject("roSGNode", "Timer")
    m.settleTimer.duration = 0.3
    m.settleTimer.observeField("fire", "onSettled")
    m.refreshTimer = CreateObject("roSGNode", "Timer")
    m.refreshTimer.duration = 900
    m.refreshTimer.repeat = true
    m.refreshTimer.observeField("fire", "loadFeed")
    m.refreshTimer.control = "start"
    m.top.setFocus(true)
    updateTabs()
    loadFeed()
end sub

' Today's date and time in the corner. When the day rolls over, redraw so "tomorrow" becomes "today".
sub onClock()
    now = CreateObject("roDateTime")
    now.ToLocalTime()
    h = now.GetHours()
    ampm = "AM"
    if h >= 12 then ampm = "PM"
    h12 = h mod 12
    if h12 = 0 then h12 = 12
    mi = now.GetMinutes()
    mm = mi.ToStr()
    if mi < 10 then mm = "0" + mm
    m.clock.text = now.GetWeekday() + ", " + monthName(now.GetMonth()) + " " + now.GetDayOfMonth().ToStr() + "   " + h12.ToStr() + ":" + mm + " " + ampm
    d = todayNum()
    if m.dayNum >= 0 and d <> m.dayNum and m.data <> invalid then
        m.keepIndex = m.list.itemFocused
        render()
    end if
    m.dayNum = d
end sub

function monthName(mo as integer) as string
    names = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    return names[mo - 1]
end function

' Days since 1970 for a YYYY-MM-DD date (calendar day, no time zone shifts).
function dayNumOf(iso as string) as integer
    dt = CreateObject("roDateTime")
    dt.FromISO8601String(iso + "T00:00:00Z")
    return Int(dt.AsSeconds() / 86400)
end function

function todayNum() as integer
    now = CreateObject("roDateTime")
    now.ToLocalTime()
    mo = now.GetMonth()
    d = now.GetDayOfMonth()
    iso = now.GetYear().ToStr() + "-"
    if mo < 10 then iso = iso + "0"
    iso = iso + mo.ToStr() + "-"
    if d < 10 then iso = iso + "0"
    return dayNumOf(iso + d.ToStr())
end function

' A date in plain words, relative to today: today, tomorrow, this Friday, next Tuesday, in 3 weeks, last week...
function relDay(iso as string) as string
    diff = dayNumOf(iso) - todayNum()
    dt = CreateObject("roDateTime")
    dt.FromISO8601String(iso + "T12:00:00Z")
    wd = dt.GetWeekday()
    if diff = 0 then return "today"
    if diff = 1 then return "tomorrow"
    if diff = -1 then return "yesterday"
    if diff >= 2 and diff <= 6 then return "this " + wd
    if diff >= 7 and diff <= 13 then return "next " + wd
    if diff >= 14 and diff <= 48 then return "in " + Int((diff + 3) / 7).ToStr() + " weeks"
    if diff > 48 then return "in " + monthName(dt.GetMonth())
    if diff <= -2 and diff >= -6 then return wd
    if diff <= -7 and diff >= -13 then return "last week"
    return Int((-diff + 3) / 7).ToStr() + " weeks ago"
end function

' Swaps each {YYYY-MM-DD} in a feed note for plain words.
function plainDates(t as string) as string
    out = ""
    i = 1
    while true
        a = Instr(i, t, "{")
        if a = 0 then exit while
        b = Instr(a, t, "}")
        if b = 0 or b - a <> 11 then exit while
        out = out + Mid(t, i, a - i) + relDay(Mid(t, a + 1, 10))
        i = b + 1
    end while
    return out + Mid(t, i)
end function

function noteOf(it as object) as string
    if str0(it.noteT) <> "" then return plainDates(str0(it.noteT))
    return str0(it.note)
end function

function statusOf(it as object) as string
    if str0(it.statusT) <> "" then return capFirst(plainDates(str0(it.statusT)))
    return str0(it.statusText)
end function

function capFirst(t as string) as string
    if t = "" then return t
    return UCase(Left(t, 1)) + Mid(t, 2)
end function

function mkFont(uri as string, size as integer) as object
    f = CreateObject("roSGNode", "Font")
    f.uri = uri
    f.size = size
    return f
end function

' ---------- feed ----------

sub loadFeed()
    m.feedTask = CreateObject("roSGNode", "FeedTask")
    m.feedTask.observeField("result", "onFeed")
    m.feedTask.observeField("error", "onFeedError")
    m.feedTask.control = "run"
end sub

sub onFeedError()
    if m.data = invalid then
        m.subLabel.text = m.feedTask.error
        m.empty.text = "Press * on the remote to try again."
        m.empty.visible = true
    else
        showToast("Couldn't refresh. Showing the last list.")
    end if
    sendPending()
end sub

sub onFeed()
    first = (m.data = invalid)
    m.data = m.feedTask.result
    print "[feed] loaded, generated "; str0(m.data.generatedAt); " via "; str0(m.data.feedVia)
    pruneMarks()
    pruneSeen()
    render()
    ' First load: start in the rows (or the list), not on the tabs.
    if first then exitTabs()
    sendPending()
end sub

' ---------- marks made on this TV ----------

function loadMarks() as object
    t = m.reg.Read("marks")
    if t <> "" then
        d = ParseJson(t)
        if d <> invalid then return d
    end if
    return {}
end function

sub saveMarks()
    m.reg.Write("marks", FormatJson(m.marks))
    m.reg.Flush()
end sub

' Every show in the feed by id (each view repeats the same show data).
function allItems() as object
    idx = {}
    d = m.data
    if d = invalid then return idx
    lists = [d.sections]
    if d.views <> invalid then
        for each k in ["upcoming", "discover", "apps"]
            if d.views[k] <> invalid then lists.Push(d.views[k])
        end for
    end if
    for each secs in lists
        for each sec in secs
            if sec.items <> invalid then
                for each it in sec.items
                    if it.id <> invalid then
                        if not idx.DoesExist(it.id) then idx[it.id] = it
                    end if
                end for
            end if
        end for
    end for
    return idx
end function

' Drop marks the feed already shows (the hourly sync applied them), or that are over 3 days old.
sub pruneMarks()
    idx = allItems()
    nowS = CreateObject("roDateTime").AsSeconds()
    changed = false
    for each id in m.marks.Keys()
        mk = m.marks[id]
        it = idx[id]
        want = (mk.act = "watch")
        applied = false
        if mk.act = "seen" or mk.act = "pass" then
            ' Seen / not interested: done once the feed has dropped the show.
            applied = (mk.sent = true and it = invalid)
        else if mk.sent = true and it <> invalid then
            applied = (bool0(it.watching) = want)
        end if
        if applied or (nowS - mk.at > 259200) then
            m.marks.Delete(id)
            changed = true
        end if
    end for
    if changed then saveMarks()
end sub

' Is this show on your list, counting marks made here that the feed doesn't show yet?
function isWatching(it as object) as boolean
    if it.id <> invalid then
        if m.marks.DoesExist(it.id) then return (m.marks[it.id].act = "watch")
    end if
    return bool0(it.watching)
end function

' Marked "I've seen it" or "Not interested" here; hidden right away, before the feed catches up.
function isHidden(it as object) as boolean
    if it.id = invalid then return false
    if not m.marks.DoesExist(it.id) then return false
    a = m.marks[it.id].act
    return (a = "seen" or a = "pass")
end function

function visibleOf(items as object) as object
    out = []
    for each it in items
        if not isHidden(it) then out.Push(it)
    end for
    return out
end function

sub addMark(id as string, act as string)
    m.marks[id] = { id: id, act: act, at: CreateObject("roDateTime").AsSeconds(), sent: false }
    saveMarks()
    sendPending()
end sub

sub sendPending()
    print "[inbox] pending marks: "; FormatJson(m.marks)
    if m.sending then
        m.sendAgain = true
        return
    end if
    out = []
    for each id in m.marks
        mk = m.marks[id]
        if mk.sent <> true then out.Push({ id: mk.id, act: mk.act, at: mk.at })
    end for
    if out.Count() = 0 then return
    m.sending = true
    m.inbox = CreateObject("roSGNode", "InboxTask")
    m.inbox.marks = out
    m.inbox.observeField("done", "onSent")
    m.inbox.control = "run"
end sub

sub onSent()
    m.sending = false
    for each key in m.inbox.sent
        parts = key.Split("|")
        id = parts[0]
        if m.marks.DoesExist(id) then
            if m.marks[id].at.ToStr() = parts[1] then m.marks[id].sent = true
        end if
    end for
    saveMarks()
    if Left(m.inbox.error, 4) = "http" then
        showToast("Couldn't sync to your phone (" + m.inbox.error + "). Will retry.")
    else if m.inbox.error = "notoken" and not m.warnedNoToken then
        m.warnedNoToken = true
        showToast("Saved on this TV. Phone sync isn't set up yet.")
    end if
    if m.sendAgain then
        m.sendAgain = false
        sendPending()
    end if
end sub

' ---------- building each view (feed + marks made here) ----------

function viewSections() as object
    d = m.data
    if d = invalid then return []
    hasViews = (d.views <> invalid)
    idx = allItems()
    if m.view = 0 then
        ' Tonight List: what you can watch tonight, then your other shows grouped by when they're out.
        ' A show you've marked Watched leaves Tonight until its next episode is out: it waits under that
        ' episode's date in the schedule, or in a Watched section at the bottom when no date is known.
        newL = []
        bingeL = []
        later = []
        watchedL = []
        for each id in idx
            it = idx[id]
            if isWatching(it) then
                nextIso = firstFuture(str0(it.statusT))
                if nextIso = "" then nextIso = firstFuture(str0(it.noteT))
                outToday = (nextIso <> "" and dayNumOf(nextIso) = todayNum())
                if isSeen(it) then
                    iso = nextAfterToday(it)
                    if iso <> "" then
                        ' Its next episode is dated: it waits in the schedule under that date.
                        later.Push({ it: it, k: isoKey(iso), g: dateLabel(iso) })
                    else
                        watchedL.Push({ it: it, k: 0 })
                    end if
                else if it.status = "now" or it.status = "done" or outToday then
                    if it.status = "now" or outToday then
                        newL.Push({ it: it, k: -isoKey(firstDate(str0(it.noteT))) })
                    else
                        bingeL.Push({ it: it, k: 0 })
                    end if
                else if it.status = "soon" or it.status = "wait" then
                    iso = firstFuture(str0(it.statusT))
                    if iso = "" then iso = firstFuture(str0(it.noteT))
                    if iso <> "" then
                        later.Push({ it: it, k: isoKey(iso), g: dateLabel(iso) })
                    else
                        g = str0(it.whenGroup)
                        if g = "" or g = "No date yet" then g = "Date not announced"
                        k = 99999999
                        if it.whenKey <> invalid then k = it.whenKey
                        later.Push({ it: it, k: k, g: g })
                    end if
                end if
            end if
        end for
        tonight = []
        for each w in sortByK(newL)
            tonight.Push(w.it)
        end for
        for each w in bingeL
            tonight.Push(w.it)
        end for
        secs = []
        if tonight.Count() > 0 then secs.Push({ key: "tonight", title: "Tonight", items: tonight })
        for each w in sortByK(later)
            if secs.Count() = 0 then
                secs.Push({ key: "later", title: w.g, items: [] })
            else if secs[secs.Count() - 1].title <> w.g or secs[secs.Count() - 1].key = "tonight" then
                secs.Push({ key: "later", title: w.g, items: [] })
            end if
            secs[secs.Count() - 1].items.Push(w.it)
        end for
        if watchedL.Count() > 0 then
            wItems = []
            for each w in sortByK(watchedL)
                wItems.Push(w.it)
            end for
            secs.Push({ key: "watched", title: "Watched", items: wItems })
        end if
        return secs
    else if m.view = 1 then
        ' Discover: hide anything you've added here.
        src = []
        if hasViews then
            if d.views.discover <> invalid then src = d.views.discover
        end if
        secs = []
        for each s in src
            items = []
            for each it in s.items
                if m.forBrowse or not isWatching(it) then items.Push(it)
            end for
            if items.Count() > 0 then secs.Push({ key: s.key, title: s.title, items: items })
        end for
        return secs
    else if m.view = 2 then
        ' Upcoming: on your list and not out yet, by release date, grouped by month.
        all = []
        have = {}
        if hasViews then
            if d.views.upcoming <> invalid then
                for each s in d.views.upcoming
                    for each it in s.items
                        have[it.id] = true
                        ' Coming-up shows stay whether or not they're on your list; undated ones only while on it.
                        if isWatching(it) or bool0(it.coming) then all.Push(it)
                    end for
                end for
            end if
        end if
        for each id in m.marks
            it = idx[id]
            if it <> invalid and not have.DoesExist(id) then
                if m.marks[id].act = "watch" and (it.status = "soon" or it.status = "wait") then all.Push(it)
            end if
        end for
        all = sortByWhen(all)
        secs = []
        for each it in all
            g = "No date yet"
            if it.whenGroup <> invalid then
                if it.whenGroup <> "" then g = it.whenGroup
            end if
            if secs.Count() = 0 then
                secs.Push({ key: "up", title: g, items: [] })
            else if secs[secs.Count() - 1].title <> g then
                secs.Push({ key: "up", title: g, items: [] })
            end if
            secs[secs.Count() - 1].items.Push(it)
        end for
        return secs
    else
        if hasViews then
            if d.views.apps <> invalid then return d.views.apps
        end if
    end if
    return []
end function

' Stable insertion sort of { it, k } by k, smallest first.
function sortByK(a as object) as object
    out = []
    for each w in a
        insertAt = out.Count()
        for j = 0 to out.Count() - 1
            if w.k < out[j].k then
                insertAt = j
                exit for
            end if
        end for
        out.Push(invalid)
        for j = out.Count() - 1 to insertAt + 1 step -1
            out[j] = out[j - 1]
        end for
        out[insertAt] = w
    end for
    return out
end function

' The {YYYY-MM-DD} dates in a feed note: the first one, or the first that's today or later.
function firstDate(t as string) as string
    a = Instr(1, t, "{")
    if a = 0 then return ""
    if Mid(t, a + 11, 1) <> "}" then return ""
    return Mid(t, a + 1, 10)
end function

function firstFuture(t as string) as string
    today = todayNum()
    i = 1
    while true
        a = Instr(i, t, "{")
        if a = 0 then return ""
        if Mid(t, a + 11, 1) <> "}" then return ""
        iso = Mid(t, a + 1, 10)
        if dayNumOf(iso) >= today then return iso
        i = a + 12
    end while
    return ""
end function

' Sorts like the feed's whenKey (month counted from 0), so exact dates and month-only dates interleave.
function isoKey(iso as string) as integer
    if Len(iso) <> 10 then return 0
    return Int(Val(Left(iso, 4))) * 10000 + (Int(Val(Mid(iso, 6, 2))) - 1) * 100 + Int(Val(Mid(iso, 9, 2)))
end function

' A section heading for a date: "Tomorrow  ·  Dec 5", "This Sunday  ·  Dec 6", "Jan 14".
function dateLabel(iso as string) as string
    d = Int(Val(Mid(iso, 9, 2))).ToStr()
    short = Left(monthName(Int(Val(Mid(iso, 6, 2)))), 3) + " " + d
    diff = dayNumOf(iso) - todayNum()
    if diff > 48 then return short
    return capFirst(relDay(iso)) + "  ·  " + short
end function

' ---------- Watched: hide a show from Tonight until its next episode ----------

' What a show's note says about its latest episode ("S6E7 out {2026-12-02}"); a new episode changes it.
function epKey(it as object) as string
    t = str0(it.noteT)
    if t = "" then t = str0(it.note)
    a = Instr(1, t, ";")
    if a > 0 then t = Left(t, a - 1)
    return str0(it.status) + "|" + t
end function

' Still watched unless an episode dated after the day you marked it is out by today.
' Shows with no dates in their notes fall back to whether the note changed.
function isSeen(it as object) as boolean
    id = str0(it.id)
    if not m.seen.DoesExist(id) then return false
    e = m.seen[id]
    ' By episode, when both the mark and the guide's note have episode numbers.
    if e.e <> invalid then
        if e.e > 0 then
            cur = latestOut(it, true)
            if cur > 0 then return (cur <= e.e)
        end if
    end if
    today = todayNum()
    dates = datesIn(str0(it.noteT) + " " + str0(it.statusT))
    for each iso in dates
        dn = dayNumOf(iso)
        if dn > e.d and dn <= today then return false
    end for
    if dates.Count() > 0 then return true
    return (e.k = epKey(it))
end function

' Episodes a show's note dates, as { v: season * 1000 + episode, d: day number }:
' "S4E5 out {date}", "new episode {date}" (the one after the latest numbered), "S5 premieres {date}".
function episodeEvents(it as object) as object
    t = str0(it.noteT)
    ev = []
    base = 0
    for each mm in CreateObject("roRegex", "S(\d+)E(\d+) out \{(\d{4}-\d{2}-\d{2})\}", "").MatchAll(t)
        v = Int(Val(mm[1])) * 1000 + Int(Val(mm[2]))
        ev.Push({ v: v, d: dayNumOf(mm[3]) })
        if v > base then base = v
    end for
    if base > 0 then
        for each mm in CreateObject("roRegex", "new episode \{(\d{4}-\d{2}-\d{2})\}", "").MatchAll(t)
            ev.Push({ v: base + 1, d: dayNumOf(mm[1]) })
        end for
    end if
    for each mm in CreateObject("roRegex", "S(\d+) premieres \{(\d{4}-\d{2}-\d{2})\}", "").MatchAll(t)
        ev.Push({ v: Int(Val(mm[1])) * 1000 + 1, d: dayNumOf(mm[2]) })
    end for
    return ev
end function

' The newest episode out (0 if the note has no episode numbers). withToday: count one dated today.
function latestOut(it as object, withToday as boolean) as integer
    today = todayNum()
    best = 0
    for each e in episodeEvents(it)
        if e.d < today or (withToday and e.d = today) then
            if e.v > best then best = e.v
        end if
    end for
    return best
end function

function epLabel(v as integer) as string
    return "S" + (v \ 1000).ToStr() + "E" + (v mod 1000).ToStr()
end function

' Every {YYYY-MM-DD} date in a note, in order.
function datesIn(t as string) as object
    out = []
    i = 1
    while true
        a = Instr(i, t, "{")
        if a = 0 then exit while
        if Mid(t, a + 11, 1) = "}" then out.Push(Mid(t, a + 1, 10))
        i = a + 1
    end while
    return out
end function

' The first date after today in a show's notes ("" if none): when a watched show's next episode is out.
function nextAfterToday(it as object) as string
    today = todayNum()
    for each iso in datesIn(str0(it.statusT) + " " + str0(it.noteT))
        if dayNumOf(iso) > today then return iso
    end for
    return ""
end function

' Takes a show off Tonight until its next episode. False if the show isn't in the feed.
' Takes a show off Tonight until an episode after the one you watched is out.
' ep: the episode you watched (season * 1000 + episode); -1 means the latest one out.
function markWatched(id as string, title as string, ep = -1 as integer) as boolean
    it = allItems()[id]
    if it = invalid then return false
    if ep < 0 then ep = latestOut(it, true)
    m.seen[id] = { k: epKey(it), d: todayNum(), e: ep }
    saveSeen()
    if it.status = "now" then
        showToast(title + " is off Tonight until the next episode")
    else
        showToast("Marked " + title + " watched")
    end if
    return true
end function

sub saveSeen()
    m.reg.Write("seen", FormatJson(m.seen))
    m.reg.Flush()
end sub

' Forget Watched marks once a new episode is out (or the show left the feed).
sub pruneSeen()
    idx = allItems()
    changed = false
    for each id in m.seen.Keys()
        it = idx[id]
        stale = (it = invalid)
        if not stale then stale = not isSeen(it)
        if stale then
            m.seen.Delete(id)
            changed = true
        end if
    end for
    if changed then saveSeen()
end sub

' Stable insertion sort on whenKey (shows with no date sort last).
function sortByWhen(a as object) as object
    out = []
    for each it in a
        k = 99999999
        if it.whenKey <> invalid then k = it.whenKey
        insertAt = out.Count()
        for j = 0 to out.Count() - 1
            kj = 99999999
            if out[j].whenKey <> invalid then kj = out[j].whenKey
            if k < kj then
                insertAt = j
                exit for
            end if
        end for
        out.Push(invalid)
        for j = out.Count() - 1 to insertAt + 1 step -1
            out[j] = out[j - 1]
        end for
        out[insertAt] = it
    end for
    return out
end function

sub render()
    if m.data = invalid then return
    if m.view = 4 then
        renderBrowse()
        return
    end if
    m.browse.visible = false
    m.list.visible = true
    m.subLabel.visible = true
    root = CreateObject("roSGNode", "ContentNode")
    m.flat = []
    clearBtn()
    newCount = 0
    showCount = 0
    for each sec in viewSections()
        if sec.items <> invalid and sec.items.Count() > 0 then
            h = root.CreateChild("ContentNode")
            h.addFields({ isHeader: true })
            h.title = str0(sec.title)
            m.flat.Push(h)
            for each it in sec.items
                w = isWatching(it)
                btn = ""   ' no row button: OK opens the popup (Watch now / Mark as watched / Remove)
                stText = statusOf(it)
                stKey = str0(it.status)
                if sec.key = "tonight" and (stKey = "soon" or stKey = "wait") then
                    ' Its new episode is out today.
                    stText = "New episode"
                    stKey = "now"
                else if sec.key = "watched" then
                    stText = "Watched"
                    stKey = "seen"
                else if sec.key = "later" and isSeen(it) then
                    ' Watched, and listed under its next episode's date: no tag.
                    stText = ""
                    stKey = "seen"
                end if
                n = root.CreateChild("ContentNode")
                n.addFields({
                    isHeader: false, showId: str0(it.id),
                    appName: str0(it.appName), appColor: str0(it.color), channelId: str0(it.channelId),
                    contentId: str0(it.contentId), mediaType: str0(it.mediaType), note: noteOf(it),
                    genre: str0(it.genre), status: stKey, statusText: stText, score: str0(it.score),
                    blurb: str0(it.blurb), rank: str0(it.rank), liked: bool0(it.liked), watching: w,
                    btnText: btn, btnFocus: false, onList: (w and (m.view = 2 or m.view = 3))
                })
                n.title = str0(it.t)
                m.flat.Push(n)
                showCount = showCount + 1
            end for
            if sec.key = "tonight" then newCount = sec.items.Count()
        end if
    end for

    ' Where focus lands: the same spot after an add/remove, else the first show.
    target = 1
    if m.keepIndex >= 0 then target = m.keepIndex
    m.keepIndex = -1
    if target > m.flat.Count() - 1 then target = m.flat.Count() - 1
    if target >= 0 then
        if m.flat[target].isHeader then
            if target + 1 < m.flat.Count() then target = target + 1 else target = target - 1
        end if
    end if
    ' Replacing the content fires a burst of focus changes; ignore them briefly.
    m.settling = true
    m.lastFocus = target
    m.list.content = root
    if target > 0 then m.list.jumpToItem = target
    m.settleTimer.control = "stop"
    m.settleTimer.control = "start"

    updated = ""
    if m.data.updated <> invalid then
        if m.data.updated <> "" then updated = "   ·   Updated " + m.data.updated
    end if
    if m.view = 0 then
        if newCount = 1 then
            m.subLabel.text = "1 show to watch tonight, then what's coming up" + updated
        else if newCount > 1 then
            m.subLabel.text = newCount.ToStr() + " shows to watch tonight, then what's coming up" + updated
        else if showCount > 0 then
            m.subLabel.text = "You're all caught up. Here's what's coming." + updated
        else
            m.subLabel.text = "Nothing on your Watch List yet" + updated
        end if
    else if m.view = 1 then
        m.subLabel.text = "Shows you can start right now that clear the bar. New and airing first." + updated
    else if m.view = 2 then
        m.subLabel.text = "Premieres and returns coming up, plus your shows that aren't out yet. Yours move to Tonight when they arrive." + updated
    else
        m.subLabel.text = "Each app's shows that clear the bar, best first." + updated
    end if

    if showCount = 0 then
        m.details.visible = false
        if m.view = 0 then
            m.empty.text = "Go to Browse, highlight a show you're watching and press OK to add it to your Watch List. It shows up here when you can watch it."
        else if m.view = 1 then
            m.empty.text = "You've been through everything here. New picks show up as the list refreshes."
        else if m.view = 2 then
            m.empty.text = "Nothing with a release date coming up right now."
        else
            m.empty.text = "Nothing to show yet. Press * to refresh."
        end if
        m.empty.visible = true
        enterTabs()
    else
        m.empty.visible = false
        if target >= 0 then showDetails(m.flat[target])
        if not m.inTabs then m.list.setFocus(true)
    end if
end sub

sub onSettled()
    m.settling = false
    i = m.list.itemFocused
    if i < 0 or i >= m.flat.Count() then return
    if m.flat[i].isHeader then
        if i + 1 < m.flat.Count() then
            m.lastFocus = i + 1
            m.list.jumpToItem = i + 1
        end if
        return
    end if
    m.lastFocus = i
    showDetails(m.flat[i])
end sub

' ---------- tabs and focus ----------

sub updateTabs()
    for i = 0 to m.tabs.Count() - 1
        if i = m.tab then
            if m.inTabs then m.tabs[i].color = "0xFF5A1FFF" else m.tabs[i].color = "0xF2F2F2FF"
        else
            m.tabs[i].color = "0x777777FF"
        end if
    end for
    t = m.tabs[m.tab]
    r = t.boundingRect()
    m.tabLine.translation = [t.translation[0], 54]
    if r.width > 0 then m.tabLine.width = r.width
    if m.inTabs then m.tabLine.height = 8 else m.tabLine.height = 4
end sub

sub enterTabs()
    clearBtn()
    m.inTabs = true
    ' Give focus to the tab row itself so the list can't keep it (and keep scrolling) behind our back.
    m.tabsGroup.setFocus(true)
    updateTabs()
end sub

sub exitTabs()
    if m.view = 4 then
        if m.rowNodes.Count() = 0 then return
        m.inTabs = false
        m.rows.setFocus(true)
        updateTabs()
        return
    end if
    if m.flat.Count() = 0 then return
    m.inTabs = false
    m.list.setFocus(true)
    updateTabs()
end sub

sub switchView(delta as integer)
    n = m.tabs.Count()
    m.tab = (m.tab + delta + n) mod n
    m.view = m.tabViews[m.tab]
    m.browsePos = [0, 0]
    updateTabs()
    render()
end sub

sub clearBtn()
    if m.btnNode <> invalid then m.btnNode.btnFocus = false
    m.btnNode = invalid
    m.col = 0
end sub

sub setCol(c as integer)
    i = m.list.itemFocused
    if i < 0 or i >= m.flat.Count() then return
    n = m.flat[i]
    if n.isHeader then return
    if c = 1 and n.btnText = "" then return
    clearBtn()
    if c = 1 then
        n.btnFocus = true
        m.btnNode = n
        m.col = 1
    end if
end sub

sub showDetails(n as object)
    if n = invalid then return
    if n.isHeader then return
    t = n.title + "   ·   " + n.appName
    if n.score <> "" then t = t + "   ·   Worth It " + n.score
    m.dTitle.text = t
    if n.blurb <> "" then m.dBlurb.text = n.blurb else m.dBlurb.text = "Added by you."
    m.details.visible = true
end sub

' Keep focus off section headers: step past one in the direction you were moving.
' Moving up onto the very first one goes to the tabs.
sub onItemFocused()
    if m.settling then return
    i = m.list.itemFocused
    if i < 0 or i >= m.flat.Count() then return
    clearBtn()
    if m.flat[i].isHeader then
        if i = 0 and m.lastFocus > 0 and not m.inTabs then
            m.lastFocus = 1
            if m.flat.Count() > 1 then m.list.jumpToItem = 1
            enterTabs()
            return
        end if
        stepDir = -1
        if i >= m.lastFocus then stepDir = 1
        target = nextShow(i, stepDir)
        if target < 0 then target = nextShow(i, -stepDir)
        if target < 0 then return
        ' Remember where we jumped to: the jump may not report itself back here.
        m.lastFocus = target
        m.list.jumpToItem = target
        showDetails(m.flat[target])
        return
    end if
    m.lastFocus = i
    showDetails(m.flat[i])
end sub

' The nearest show (not a header) from i in a direction, or -1.
function nextShow(i as integer, stepDir as integer) as integer
    j = i + stepDir
    while j >= 0 and j < m.flat.Count()
        if not m.flat[j].isHeader then return j
        j = j + stepDir
    end while
    return -1
end function

' ---------- actions ----------

sub onSelect()
    i = m.list.itemSelected
    if i < 0 or i >= m.flat.Count() then return
    n = m.flat[i]
    if n.isHeader then return
    if m.col = 1 then
        doButton(n, i)
        return
    end if
    openMenu(n, "list")
end sub

sub doButton(n as object, i as integer)
    if n.showId = "" then return
    if n.btnText = "Watched" then
        if not markWatched(n.showId, n.title) then return
        m.keepIndex = i
        render()
        return
    end if
    if n.btnText = "+ Tonight" then
        addMark(n.showId, "watch")
        if n.status = "soon" or n.status = "wait" then
            showToast("Added " + n.title + ". It's under Coming up until it's out.")
        else
            showToast("Added " + n.title + " to Tonight")
        end if
    else
        addMark(n.showId, "unwatch")
        showToast("Removed " + n.title)
    end if
    m.keepIndex = i
    render()
end sub

' ---------- the Watch / Remove popup ----------

sub openMenu(n as object, from as string)
    m.menuNode = n
    m.menuFrom = from
    m.menuTitle.text = n.title
    if n.watching then
        labels = ["Watch now"]
        m.menuActions = ["watch"]
        ' Mark as watched: only for a show you can watch tonight that isn't marked already.
        it = allItems()[n.showId]
        if it <> invalid then
            nextIso = firstFuture(str0(it.statusT))
            if nextIso = "" then nextIso = firstFuture(str0(it.noteT))
            outToday = (nextIso <> "" and dayNumOf(nextIso) = todayNum())
            if isSeen(it) then
                labels.Push("Not watched yet")
                m.menuActions.Push("unseen")
            else if it.status = "now" or it.status = "done" or outToday then
                withT = latestOut(it, true)
                before = latestOut(it, false)
                if withT > before and before > 0 then
                    ' A new episode is due today: say which one you watched.
                    labels.Push("Watched " + epLabel(withT) + " (out today)")
                    m.menuActions.Push("watched")
                    labels.Push("Watched " + epLabel(before) + " only")
                    m.menuActions.Push("watchedPrev")
                else
                    labels.Push("Mark as watched")
                    m.menuActions.Push("watched")
                end if
            end if
        end if
        labels.Push("Remove from Watch List")
        m.menuActions.Push("remove")
    else
        labels = ["Add to Watch List", "I've seen it", "Not interested"]
        m.menuActions = ["add", "seen", "pass"]
    end if
    c = CreateObject("roSGNode", "ContentNode")
    for each l in labels
        o = c.CreateChild("ContentNode")
        o.title = l
    end for
    m.menuList.numRows = labels.Count()
    m.menuBg.height = 160 + labels.Count() * 96
    m.menuList.content = c
    m.menuList.jumpToItem = 0
    m.menu.visible = true
    m.menuList.setFocus(true)
end sub

sub closeMenu()
    m.menu.visible = false
    if m.menuFrom = "rows" then m.rows.setFocus(true) else m.list.setFocus(true)
end sub

sub onMenuSelected()
    n = m.menuNode
    pick = m.menuList.itemSelected
    closeMenu()
    if n = invalid or pick < 0 or pick >= m.menuActions.Count() then return
    act = m.menuActions[pick]
    if act = "watch" then
        launchShow(n)
        return
    end if
    if act = "watched" then
        if not markWatched(n.showId, n.title) then return
    else if act = "watchedPrev" then
        it = allItems()[n.showId]
        if it = invalid then return
        if not markWatched(n.showId, n.title, latestOut(it, false)) then return
    else if act = "unseen" then
        if m.seen.DoesExist(n.showId) then m.seen.Delete(n.showId)
        saveSeen()
        showToast(n.title + " is back on your list")
    else if act = "add" then
        addMark(n.showId, "watch")
        if n.status = "soon" or n.status = "wait" then
            showToast("Added " + n.title + " to your Watch List. The Tonight List has it under its date.")
        else
            showToast("Added " + n.title + " to your Watch List")
        end if
    else if act = "seen" then
        addMark(n.showId, "seen")
        showToast("Got it. " + n.title + " won't show up again.")
    else if act = "pass" then
        addMark(n.showId, "pass")
        showToast(n.title + " is hidden. You won't see it again.")
    else
        addMark(n.showId, "unwatch")
        if m.seen.DoesExist(n.showId) then
            m.seen.Delete(n.showId)
            saveSeen()
        end if
        showToast("Removed " + n.title + " from your Watch List")
    end if
    if m.menuFrom = "rows" then
        m.keepShow = { id: n.showId, row: m.rowTitles[m.browsePos[0]], col: m.browsePos[1] }
    else
        m.keepIndex = m.list.itemFocused
    end if
    render()
end sub

sub onLaunched()
    if not m.launchTask.ok then
        showToast("Couldn't open " + m.launchName + ". Is it installed?")
    end if
end sub

sub showToast(t as string)
    m.toast.text = t
    m.toast.visible = true
    m.toastBg.visible = true
    m.toastTimer.control = "stop"
    m.toastTimer.control = "start"
end sub

sub hideToast()
    m.toast.visible = false
    m.toastBg.visible = false
end sub

function bool0(v) as boolean
    t = type(v)
    if t = "roBoolean" or t = "Boolean" then return v
    return false
end function

function str0(v) as string
    if v = invalid then return ""
    t = type(v)
    if t = "roString" or t = "String" then return v
    if t = "roInt" or t = "Integer" or t = "roFloat" or t = "Float" or t = "Double" or t = "roDouble" or t = "LongInteger" then
        return Int(v).ToStr()
    end if
    return ""
end function

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.menu.visible then
        if key = "back" then closeMenu()
        return true
    end if
    if key = "options" then
        showToast("Refreshing…")
        loadFeed()
        return true
    end if
    ' Rewind / fast-forward change views from anywhere, even far down a list.
    if key = "rewind" or key = "fastforward" then
        d = 1
        if key = "rewind" then d = -1
        m.keepIndex = -1
        switchView(d)
        return true
    end if
    ' Trust where focus really is, not just our flag: Left/Right only change views on the tab row.
    if m.list.hasFocus() or m.rows.hasFocus() then
        if m.inTabs then
            m.inTabs = false
            updateTabs()
        end if
    else if not m.inTabs then
        m.inTabs = true
        updateTabs()
    end if
    if m.inTabs then
        if key = "right" then
            switchView(1)
            return true
        else if key = "left" then
            switchView(-1)
            return true
        else if key = "down" or key = "OK" then
            exitTabs()
            return true
        end if
        return false
    end if
    ' In Browse's rows: the rows scroll themselves; keys that reach here are at a row's end.
    if m.view = 4 then
        if key = "play" then
            launchShow(posterAt(m.browsePos))
        else if key = "up" or key = "back" then
            enterTabs()
        end if
        return true
    end if
    ' In the list.
    if key = "right" then
        setCol(1)
        return true
    else if key = "left" then
        setCol(0)
        return true
    else if key = "up" or key = "back" then
        enterTabs()
        return true
    end if
    return false
end function

' ---------- Browse: poster rows ----------

' Rows built from the other views: your shows, new and airing, the rest of Discover, coming up, then each app.
function browseRows() as object
    saved = m.view
    m.forBrowse = true
    rows = []
    ' Watch List: every show you've added, in the Tonight List's order (tonight first, then by date).
    m.view = 0
    mine = []
    for each sec in viewSections()
        for each it in sec.items
            mine.Push(it)
        end for
    end for
    if mine.Count() > 0 then rows.Push({ title: "Watch List", items: mine })
    m.view = 1
    airing = []
    rest = []
    for each sec in viewSections()
        for each it in sec.items
            if it.status = "now" then airing.Push(it) else rest.Push(it)
        end for
    end for
    airing = visibleOf(airing)
    rest = visibleOf(rest)
    if airing.Count() > 0 then rows.Push({ title: "New episodes out now", items: airing })
    if rest.Count() > 0 then rows.Push({ title: "Worth starting", items: rest })
    m.view = 2
    coming = []
    for each sec in viewSections()
        for each it in sec.items
            if coming.Count() < 40 and not isHidden(it) then coming.Push(it)
        end for
    end for
    if coming.Count() > 0 then rows.Push({ title: "Coming up", items: coming })
    m.view = 3
    for each sec in viewSections()
        items = visibleOf(sec.items)
        if items.Count() > 0 then rows.Push({ title: "Top on " + str0(sec.title), items: items })
    end for
    m.view = saved
    m.forBrowse = false
    return rows
end function

sub renderBrowse()
    m.list.visible = false
    m.subLabel.visible = false
    m.details.visible = false
    m.empty.visible = false
    m.browse.visible = true
    root = CreateObject("roSGNode", "ContentNode")
    m.rowNodes = []
    m.rowTitles = []
    for each r in browseRows()
        row = root.CreateChild("ContentNode")
        row.title = r.title
        m.rowTitles.Push(r.title)
        nodes = []
        for each it in r.items
            n = row.CreateChild("ContentNode")
            n.addFields({
                showId: str0(it.id), poster: str0(it.poster), backdrop: str0(it.backdrop),
                appName: str0(it.appName), channelId: str0(it.channelId), contentId: str0(it.contentId),
                mediaType: str0(it.mediaType), status: str0(it.status), statusText: statusOf(it), note: noteOf(it),
                genre: str0(it.genre), score: str0(it.score), blurb: str0(it.blurb), watching: isWatching(it),
                showCheck: (isWatching(it) and r.title <> "Watch List")
            })
            n.title = str0(it.t)
            nodes.Push(n)
        end for
        m.rowNodes.Push(nodes)
    end for
    m.rows.content = root
    if m.rowNodes.Count() = 0 then
        m.empty.text = "Nothing to show yet. Press * to refresh."
        m.empty.visible = true
        enterTabs()
        return
    end if
    ' Stay on the same poster after a refresh or an add/remove.
    r = m.browsePos[0]
    c = m.browsePos[1]
    if m.keepShow <> invalid then
        found = findPoster(m.keepShow.id, m.keepShow.row)
        if found = invalid then
            ' It left that row (taken off Tonight): stay at the same spot in the row.
            for ri = 0 to m.rowTitles.Count() - 1
                if m.rowTitles[ri] = m.keepShow.row then found = [ri, m.keepShow.col]
            end for
        end if
        if found = invalid then found = findPoster(m.keepShow.id, "")
        if found <> invalid then
            r = found[0]
            c = found[1]
        end if
        m.keepShow = invalid
    end if
    if r >= m.rowNodes.Count() then r = m.rowNodes.Count() - 1
    if c >= m.rowNodes[r].Count() then c = m.rowNodes[r].Count() - 1
    if c < 0 then c = 0
    m.browsePos = [r, c]
    if r > 0 or c > 0 then m.rows.jumpToRowItem = [r, c]
    showHero(m.rowNodes[r][c])
    if not m.inTabs then m.rows.setFocus(true)
end sub

' Where a show is in the rows: in the row with that title, or (title "") the first row that has it.
function findPoster(id as string, rowTitle as string) as object
    for r = 0 to m.rowNodes.Count() - 1
        if rowTitle = "" or m.rowTitles[r] = rowTitle then
            for c = 0 to m.rowNodes[r].Count() - 1
                if m.rowNodes[r][c].showId = id then return [r, c]
            end for
        end if
    end for
    return invalid
end function

function posterAt(at as object) as object
    if at = invalid or at.Count() < 2 then return invalid
    r = at[0]
    c = at[1]
    if r < 0 or r >= m.rowNodes.Count() then return invalid
    if c < 0 or c >= m.rowNodes[r].Count() then return invalid
    return m.rowNodes[r][c]
end function

sub onPosterFocused()
    n = posterAt(m.rows.rowItemFocused)
    if n = invalid then return
    m.browsePos = [m.rows.rowItemFocused[0], m.rows.rowItemFocused[1]]
    showHero(n)
end sub

sub showHero(n as object)
    if n = invalid then return
    m.hTitle.text = n.title
    st = n.statusText
    if n.note <> "" then st = n.note
    m.hStatus.text = st
    parts = [n.appName]
    if n.score <> "" then parts.Push("Worth It " + n.score)
    if n.genre <> "" then parts.Push(n.genre)
    if n.watching then parts.Push("On your Watch List")
    m.hMeta.text = parts.Join("   ·   ")
    m.hBlurb.text = n.blurb
    if n.backdrop <> "" then m.heroArt.uri = n.backdrop else m.heroArt.uri = n.poster
end sub

sub onPosterSelected()
    sel = m.rows.rowItemSelected
    if posterAt(sel) = invalid then return
    m.browsePos = [sel[0], sel[1]]
    togglePoster()
end sub

sub launchShow(n as object)
    if n = invalid then return
    if n.channelId = "" then
        showToast("Open " + n.appName + " to watch " + n.title)
        return
    end if
    showToast("Opening " + n.title + " in " + n.appName + "…")
    m.launchTask = CreateObject("roSGNode", "LaunchTask")
    m.launchTask.target = { channelId: n.channelId, contentId: n.contentId, mediaType: n.mediaType }
    m.launchTask.observeField("done", "onLaunched")
    m.launchName = n.appName
    m.launchTask.control = "run"
end sub

' OK on a poster asks what to do with it (see openMenu).
sub togglePoster()
    n = posterAt(m.browsePos)
    if n = invalid or n.showId = "" then return
    m.keepShow = invalid
    openMenu(n, "rows")
end sub
