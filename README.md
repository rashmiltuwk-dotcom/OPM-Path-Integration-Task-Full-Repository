Repository has multiple components, older files that are kept for record keeping will be labelled (NAME)_DO_NOT_USE.

Main focus of repository:

updated_pipeline:

Used for neural analysis preprocessing, some steps are to be done manually:

STEP ONE:

psd_noise: USED TO DETECT BAD CHANNELS.

Drag your mouse over the channels highlighted in black, this can be as conservative or liberal as you would like but you have to remove all the noisy channels.

Also note, the dead channels below will be removed as well.

*BEFORE*

<img width="702" height="628" alt="Screenshot 2026-11-30 113551" src="https://github.com/user-attachments/assets/16cd49a3-4804-43fc-9769-bdf67e9be9d8" />

*AFTER*

<img width="702" height="628" alt="Screenshot 2026-11-30 114616" src="https://github.com/user-attachments/assets/344db4ca-e895-4374-a4c4-90e5882beb31" />

After you are done, close out of the window. The command window will give you the bad channel list, that you will use to exclude sensors.

*EXAMPLE*

Selected 72 channel(s): X8 X11 X13 X14 X38 X57 X64 Y11 Y14 Y20 Y22 Y57 Y64 Z8 Z13 Z14 Z20 Z57 Z64 X1 X6 X9 X16 X17 X19 X22 X25 X30 X31 X45 X49 X50 X52 X54 X59 X61 X62 Y1 Y6 Y9 Y16 Y17 Y19 Y25 Y30 Y31 Y45 Y49 Y50 Y52 Y54 Y59 Y61 Y63 Z1 Z6 Z9 Z16 Z17 Z18 Z19 Z25 Z30 Z31 Z45 Z49 Z50 Z52 Z54 Z59 Z61 Z63

This list will be added to the config.m file, where the dropped channels are to be noted for exclusion as mentioned above.

<img width="882" height="630" alt="Screenshot 2026-11-30 114433" src="https://github.com/user-attachments/assets/47918727-dd1d-4204-89fb-10fb8bffcfe0" />

