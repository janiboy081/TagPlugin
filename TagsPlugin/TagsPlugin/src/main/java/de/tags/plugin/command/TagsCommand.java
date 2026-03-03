package de.tags.plugin.command;
import de.tags.plugin.TagsPlugin;
import de.tags.plugin.gui.MainMenuGUI;
import org.bukkit.command.*;
import org.bukkit.entity.Player;
import org.jetbrains.annotations.NotNull;
public class TagsCommand implements CommandExecutor {
    private final TagsPlugin plugin;
    private final MainMenuGUI mainMenu;
    public TagsCommand(TagsPlugin plugin) { this.plugin = plugin; this.mainMenu = new MainMenuGUI(plugin); }
    @Override
    public boolean onCommand(@NotNull CommandSender sender, @NotNull Command cmd, @NotNull String label, @NotNull String[] args) {
        if (!(sender instanceof Player player)) { sender.sendMessage("Nur fuer Spieler!"); return true; }
        if (!player.hasPermission("tags.use")) { player.sendMessage(plugin.getTagManager().formatMsg("no-permission")); return true; }
        mainMenu.open(player); return true;
    }
}
