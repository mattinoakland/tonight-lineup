sub init()
    m.top.functionName = "send"
end sub

' Writes each TV mark as a small file in the repo's inbox/ folder. The hourly sync applies
' them to the watch list on claude.ai and deletes them. Needs a GitHub token in secrets.json.
sub send()
    sent = []
    m.top.error = ""
    cfg = ParseJson(ReadAsciiFile("pkg:/config.json"))
    sec = invalid
    txt = ReadAsciiFile("pkg:/secrets.json")
    if txt <> "" then sec = ParseJson(txt)
    if sec = invalid or sec.githubToken = invalid or sec.githubToken = "" or cfg = invalid or cfg.inboxRepo = invalid then
        m.top.error = "notoken"
        m.top.sent = sent
        m.top.done = true
        return
    end if
    base = "https://api.github.com/repos/" + cfg.inboxRepo + "/contents/inbox/"
    for each mk in m.top.marks
        body = FormatJson({ id: mk.id, act: mk.act, at: mk.at })
        ba = CreateObject("roByteArray")
        ba.FromAsciiString(body)
        safe = mk.id.Replace(":", "_")
        name = mk.at.ToStr() + "-" + mk.act + "-" + safe + ".json"
        req = FormatJson({ message: "TV: " + mk.act + " " + mk.id, content: ba.ToBase64String(), branch: "main" })
        ut = CreateObject("roUrlTransfer")
        ut.SetCertificatesFile("common:/certs/ca-bundle.crt")
        ut.InitClientCertificates()
        ut.SetRequest("PUT")
        ut.SetUrl(base + name)
        ut.AddHeader("Authorization", "Bearer " + sec.githubToken)
        ut.AddHeader("Accept", "application/vnd.github+json")
        ut.AddHeader("X-GitHub-Api-Version", "2022-11-28")
        ut.AddHeader("User-Agent", "TonightsLineup-Roku")
        ut.AddHeader("Content-Type", "application/json")
        port = CreateObject("roMessagePort")
        ut.SetMessagePort(port)
        code = 0
        reason = ""
        if ut.AsyncPostFromString(req) then
            msg = wait(15000, port)
            if msg <> invalid then
                code = msg.GetResponseCode()
                reason = msg.GetFailureReason()
                if code < 200 or code >= 300 then reason = reason + " " + Left(msg.GetString(), 300)
            else
                ut.AsyncCancel()
                reason = "timed out"
            end if
        else
            reason = "could not start request"
        end if
        print "[inbox] PUT inbox/"; name; " -> "; code; " "; reason
        ' 201 created; 422 means that exact file already exists, so it was sent before.
        if code = 201 or code = 200 or code = 422 then
            sent.Push(mk.id + "|" + mk.at.ToStr())
        else
            m.top.error = "http " + code.ToStr()
        end if
    end for
    m.top.sent = sent
    m.top.done = true
end sub
