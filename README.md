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

Please note that you can move to the latter half of the Power Spectral Density to assess the sensors better.

After you are done, close out of the window. The command window will give you the bad channel list, that you will use to exclude sensors.

*EXAMPLE*

Selected 70 channel(s): X1 X6 X9 X16 X17 X19 X22 X25 X30 X31 X45 X49 X50 X52 X54 X59 X61 X62 X63 Y1 Y6 Y9 Y16 Y17 Y19 Y25 Y30 Y31 Y45 Y49 Y50 Y52 Y54 Y59 Y61 Y63 Z1 Z6 Z9 Z16 Z17 Z18 Z19 Z25 Z30 Z31 Z45 Z49 Z50 Z52 Z54 Z59 Z61 Z63 X13 X64 Y64 Z13 Z14 Z57 Z64 Y14 Y57 X11 X14 X38 X57 Y11 Y20 Y22

This list will be added to the config.m file, where the dropped channels are to be noted for exclusion as mentioned above.

<img width="872" height="437" alt="image" src="https://github.com/user-attachments/assets/b6d33502-f1ff-4403-b49c-77db37042077" />

Within the config.m another setting needs to be changed for which a further analysis is to be run, labelled here as the nav_channels; run nav_channel_trigger.m to indicate which analogue channels are relevant for the analysis.

After triggers are set, the HALO positions.tsv is to be made. In order to do so, direct the file pathing to the appropriate file pathing at the top:


