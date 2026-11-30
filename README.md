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

<img width="702" height="628" alt="Screenshot 2026-11-30 113933" src="https://github.com/user-attachments/assets/e4647c5f-1c56-493b-ac0c-6501c6462a25" />

After you are done, close out of the window. The command window will give you the bad channel list, that you will use to exclude sensors.
