on run argv
    set job to item 1 of argv
    set cmd to "/usr/bin/env -i PATH=/usr/bin:/bin /bin/sh -c " & quoted form of job & " ChargeLeaf"
    repeat with i from 2 to count of argv
        set cmd to cmd & " " & quoted form of (item i of argv)
    end repeat
    do shell script cmd with administrator privileges with prompt "小满充电需要设置电池充电上限。授权在退出应用时结束。"
end run
