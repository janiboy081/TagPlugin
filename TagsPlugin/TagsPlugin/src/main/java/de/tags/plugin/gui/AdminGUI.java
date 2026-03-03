package de.tags.plugin.gui;
import de.tags.plugin.TagsPlugin;
import de.tags.plugin.model.TeamTag;
import de.tags.plugin.util.ColorUtil;
import org.bukkit.Bukkit;
import org.bukkit.Material;
import org.bukkit.OfflinePlayer;
import org.bukkit.entity.Player;
import org.bukkit.inventory.Inventory;
import java.util.*;
public class AdminGUI {
    private final TagsPlugin plugin;
    public AdminGUI(TagsPlugin plugin) { this.plugin = plugin; }
    public void open(Player player) {
        String title = ColorUtil.colorize(plugin.getConfig().getString("gui.admin-title", "&cAdmin"));
        Inventory inv = Bukkit.createInventory(null, 54, title);
        GUIHelper.fillBorder(inv, 54);
        inv.setItem(10, GUIHelper.buildItem(Material.COMMAND_BLOCK, "&aConfig neu laden",
            List.of("&7Laedt Tags aus config.yml", "&eKlicken")));
        Map<UUID, TeamTag> allTeams = plugin.getTeamTagManager().getAll();
        int[] slots = {19,20,21,22,23,24,25,28,29,30,31,32,33,34,37,38,39,40,41,42,43};
        int i = 0;
        for (Map.Entry<UUID, TeamTag> entry : allTeams.entrySet()) {
            if (i >= slots.length) break;
            UUID uuid = entry.getKey(); TeamTag tt = entry.getValue();
            OfflinePlayer op = Bukkit.getOfflinePlayer(uuid);
            String name = op.getName() != null ? op.getName() : uuid.toString().substring(0, 8);
            inv.setItem(slots[i++], GUIHelper.buildItem(Material.NAME_TAG, "&6" + name + "'s Team-Tag",
                List.of("&7Besitzer: &f" + name, "&7Tag: " + tt.getFormatted(), "", "&cRechtsklick: Tag loeschen")));
        }
        inv.setItem(45, GUIHelper.buildItem(Material.ARROW, "&7<< Zurueck", List.of()));
        player.openInventory(inv);
    }
}
