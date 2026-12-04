sub init()
    m.top.functionName = "load"
end sub

sub load()
    cfgText = ReadAsciiFile("pkg:/config.json")
    cfg = ParseJson(cfgText)
    if cfg = invalid or cfg.feedUrl = invalid or cfg.feedUrl = "" then
        m.top.error = "No feed address set in config.json"
        return
    end if
    ut = CreateObject("roUrlTransfer")
    ut.SetCertificatesFile("common:/certs/ca-bundle.crt")
    ut.InitClientCertificates()
    ut.EnableEncodings(true)
    ut.AddHeader("User-Agent", "TonightsLineup-Roku")
    url = cfg.feedUrl
    if cfg.token <> invalid and cfg.token <> "" then
        ut.AddHeader("Authorization", "Bearer " + cfg.token)
        ut.AddHeader("Accept", "application/vnd.github.raw")
    end if
    sep = "?"
    if Instr(1, url, "?") > 0 then sep = "&"
    ut.SetUrl(url + sep + "t=" + CreateObject("roDateTime").AsSeconds().ToStr())
    port = CreateObject("roMessagePort")
    ut.SetMessagePort(port)
    if not ut.AsyncGetToString() then
        m.top.error = "Couldn't start download"
        return
    end if
    msg = wait(15000, port)
    if msg = invalid then
        ut.AsyncCancel()
        m.top.error = "The lineup took too long to load"
        return
    end if
    if msg.GetResponseCode() <> 200 then
        m.top.error = "Couldn't load the lineup (error " + msg.GetResponseCode().ToStr() + ")"
        return
    end if
    data = ParseJson(msg.GetString())
    if data = invalid or data.sections = invalid then
        m.top.error = "The lineup file was unreadable"
        return
    end if
    m.top.result = data
end sub
