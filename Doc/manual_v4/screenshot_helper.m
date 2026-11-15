% GRIM v4.0 Manual --- programmatic screenshot helper
%
% Established in Session 1 (skeleton): GRIM_GUI() and its child dialogs
% are classic figure()+uicontrol/uipanel windows, NOT uifigure/App
% Designer. exportgraphics() does NOT rasterize uicontrol/uipanel content
% (it silently drops them with a "UI components will not be included"
% warning and exports only axes-based graphics, e.g. an embedded icon).
% getframe() on the figure handle DOES capture the full rendered window
% (it grabs actual pixels), and is the method to use for every shot in
% the user manual screenshot list.
%
% Usage pattern for a new screenshot (adapt per dialog):
%
%   GRMs_PathAdd;
%   GRIM_GUI();                      % or open whichever dialog/window
%   drawnow; pause(1.5); drawnow;    % let it fully render first
%
%   figs = findall(0, 'Type', 'figure');
%   target = figs(1);                % or match figs(i).Name for a
%                                     % specific window if several are open
%
%   frame = getframe(target);
%   imwrite(frame.cdata, 'Doc/manual_v4/figures/<name>.png');
%
%   close all force;                 % clean up before the next shot
%
% Notes:
%   - Give the window >=1-2s to render (pause + drawnow) before capture;
%     grabbing too early can catch a partially-drawn frame.
%   - Some dialogs are modal and block until closed -- for those, either
%     drive them via their callbacks/timers from the script, or capture
%     from a second MATLAB process while the first blocks (not yet
%     needed for gui_main.png; revisit if a modal dialog blocks capture).
%   - findall(0,'Type','figure') returns ALL open figures; when multiple
%     are open (e.g. main window + a child dialog), match by figs(i).Name
%     to grab the right one, as gui_screenshot.m historically did.
%   - This file is documentation/reference, not called by the manual
%     build itself.
