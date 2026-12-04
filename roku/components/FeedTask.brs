sub init()
    m.top.functionName = "load"
end sub

' Loads feed.json. The GitHub API copy is always fresh; raw.githubusercontent.com can be up to
' 5 minutes stale, so it is only the fallback.
sub load()
    cfg = ParseJson(ReadAsciiFile("pkg:/config.json"))
    if cfg = invalid or cfg.feedUrl = invalid or cfg.feedUrl = "" then
        m.top.error = "No feed address set in config.json"
        return
    end if
    token = ""
    txt = ReadAsciiFile("pkg:/secrets.json")
    if txt <> "" then
        sec = ParseJson(txt)
        if sec <> invalid and sec.githubToken <> invalid then token = sec.githubToken
    end if
    data = invalid
    err = ""
    if cfg.inboxRepo <> invalid and cfg.inboxRepo <> "" then
        r = fetch("https://api.github.com/repos/" + cfg.inboxRepo + "/contents/feed.json?ref=main", token)
        if r.data <> invalid then
            data = r.data
            data.feedVia = "api"
        else
            print "[feed] API fetch failed: "; r.err; " - trying raw"
        end if
    end if
    if data = invalid then
        r = fetch(cfg.feedUrl, "")
        data = r.data
        err = r.err
        if data <> invalid then data.feedVia = "raw"
    end if
    if data = invalid then
        m.top.error = err
        return
    end if
    m.top.result = data
end sub

function fetch(url as string, token as string) as object
    ut = CreateObject("roUrlTransfer")
    ut.SetCertificatesFile("common:/certs/ca-bundle.crt")
    ut.InitClientCertificates()
    ut.EnableEncodings(true)
    ut.AddHeader("User-Agent", "TonightsLineup-Roku")
    if Instr(1, url, "api.github.com") > 0 then
        ut.AddHeader("Accept", "application/vnd.github.raw")
        ut.AddHeader("X-GitHub-Api-Version", "2022-11-28")
        if token <> "" then ut.AddHeader("Authorization", "Bearer " + token)
    end if
    ut.SetUrl(url)
    port = CreateObject("roMessagePort")
    ut.SetMessagePort(port)
    if not ut.AsyncGetToString() then return { data: invalid, err: "Couldn't start download" }
    msg = wait(15000, port)
    if msg = invalid then
        ut.AsyncCancel()
        return { data: invalid, err: "The lineup took too long to load" }
    end if
    if msg.GetResponseCode() <> 200 then
        return { data: invalid, err: "Couldn't load the lineup (error " + msg.GetResponseCode().ToStr() + ")" }
    end if
    data = ParseJson(msg.GetString())
    if data = invalid or data.sections = invalid then return { data: invalid, err: "The lineup file was unreadable" }
    return { data: data, err: "" }
end function
