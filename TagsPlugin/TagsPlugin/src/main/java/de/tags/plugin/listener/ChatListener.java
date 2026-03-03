package de.tags.plugin.listener;
import de.tags.plugin.TagsPlugin;
import de.tags.plugin.gui.TeamTagGUI;
import de.tags.plugin.manager.*;
import de.tags.plugin.util.ColorUtil;
import org.bukkit.entity.Player;
import org.bukkit.event.*;
import org.bukkit.event.player.AsyncPlayerChatEvent;
import java.util.UUID;
@SuppressWarnings("deprecation")
public class ChatListener implements Listener {
    private final TagsPlugin plugin;
    private final TeamTagGUI teamTagGUI;
    public ChatListener(TagsPlugin plugin) { this.plugin = plugin; this.teamTagGUI = new TeamTagGUI(plugin); }
    @EventHandler(priority = EventPriority.HIGHEST)
    public void onChat(AsyncPlayerChatEvent e) {
        Player player = e.getPlayer(); UUID uuid = player.getUniqueId();
        TagManager tm = plugin.getTagManager();
        if (plugin.getChatInputManager().isExpecting(uuid, "team_name")) {
            e.setCancelled(true);
            plugin.getChatInputManager().clearInput(uuid);
            String input = e.getMessage().trim();
            if (input.equalsIgnoreCase("cancel")) {
                plugin.getServer().getScheduler().runTask(plugin, () -> teamTagGUI.open(player));
                return;
            }
            if (!input.matches("[a-zA-Z0-9_]+")) { player.sendMessage(tm.formatMsg("team-name-invalid")); return; }
            if (input.length() > 16) { player.sendMessage(tm.formatMsg("team-name-too-long")); return; }
            plugin.getServer().getScheduler().runTask(plugin, () -> {
                plugin.getTeamTagManager().createTeamTag(uuid, input, "&f");
                teamTagGUI.openColorPicker(player);
                player.sendMessage(tm.formatMsg("team-color-prompt"));
            });
            return;
        }
        String activeTag = tm.getActiveTagFormatted(player, plugin.getTeamTagManager());
        if (activeTag != null) {
            e.setFormat(activeTag + " \u00a7f" + player.getName() + "\u00a77: \u00a7f%2$s");
        }
    }
}
