Alethic-Stellogen End-to-End Tests
==================================

Check phase with visible, invisible, check-weight, and CSV report:
  $ sgen check --report report.csv alethic/basics.sg
  dog #0 [<default>]: 1
  cerberus #0 [<default>]: 0
  dog #0 [<default>]: -1
  dog #1 [<default>]: -1
  $ cat report.csv
  gardien,switching,verdict,weight,vertices
  dog #0,<default>,visible,1,2
  cerberus #0,<default>,visible,0,1
  dog #0,<default>,visible,1,2
  cerberus #0,<default>,visible,0,1
  dog #0,<default>,visible,0,2
  cerberus #0,<default>,visible,0,1
  dog #0,<default>,invisible,-1,3
  dog #1,<default>,invisible,-1,3
  dog #0,<default>,invisible,-1,3
  dog #1,<default>,invisible,-1,3
  dog #0,<default>,invisible,-1,4
  dog #1,<default>,invisible,-1,4
  dog #2,<default>,invisible,-1,4
  dog #0,<default>,visible,0,5
  dog #1,<default>,visible,0,5
  dog #2,<default>,visible,0,5

Run phase with exec-weight:
  $ sgen run alethic/basics.sg
  [(%wo a)]: 0
  [(out a)]: 1

Failure diagnostics with custom --bound:
  $ sgen check --bound 5 --max-nodes 500 alethic/failures.sg
  error: visible failed: dog #0 [switching: <default>]: negative_weight (-1)
    --> alethic/failures.sg:5:2
  
      5 | §(visible #d-eq #dogs-eq)
        |  ^
  
  error: invisible failed: no_negative_weight (every gardien and switching had weight >= 0)
    --> alethic/failures.sg:9:2
  
      9 | §(invisible #d-fu #dog-fu)
        |  ^
  
  error: visible failed: dog #0: side_polarity (design star 0 ray 0 is not positive: (-%fu X))
    --> alethic/failures.sg:12:2
  
     12 | §(visible #d-bad-pol #dog-fu)
        |  ^
  
  error: visible failed: dog #0: closed_component (from design star 1) [switching: <default>]
    --> alethic/failures.sg:16:2
  
     16 | §(visible #d-closed #g-closed)
        |  ^
  
  error: visible failed: dog #0: sn_not_established
    --> alethic/failures.sg:20:2
  
     20 | §(visible #d-loop #g-loop)
        |  ^
  
  [1]
