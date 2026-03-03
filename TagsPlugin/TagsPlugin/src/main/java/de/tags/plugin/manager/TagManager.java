package de.tags.plugin.manager;
import de.tags.plugin.TagsPlugin;
import de.tags.plugin.model.Tag;
import de.tags.plugin.util.ColorUtil;
import org.bukkit.configuration.file.*;
import org.bukkit.entity.Player;
import java.io.*;
import java.util.*;
public class TagManager {
    private final TagsPlugin plugin;
    private final List<Tag> tags = new ArrayList<>();
    private final Map<UUID, String> playerTags = new HashMap<>();
    private File dataFile;
    private FileConfiguration dataConfig;

    public TagManager(TagsPlugin plugin) { this.plugin = plugin; loadTags(); loadData(); }

    private void loadTags() {
        tags.clear();
        for (Map<?,?> m : plugin.getConfig().getMapList("tags")) {
            String id   = (String) m.get("id");
            String name = (String) m.get("name");
            String dn   = (String) m.get("displayName");
            String mat  = (String) m.get("material");
            String perm = (String) m.get("permission");
            List<String> lore = new ArrayList<>();
            if (m.get("lore") instanceof List<?> l) l.forEach(o -> lore.add((String)o));
            tags.add(new Tag(id, name, dn, lore, mat, perm));
        }
    }

    private void loadData() {
        dataFile = new File(plugin.getDataFolder(), "tags_data.yml");
        if (!dataFile.exists()) { plugin.getDataFolder().mkdirs(); try { dataFile.createNewFile(); } catch (IOException e) {} }
        dataConfig = YamlConfiguration.loadConfiguration(dataFile);
        var sec = dataConfig.getConfigurationSection("players");
        if (sec != null) sec.getKeys(false).forEach(k -> { try { playerTags.put(UUID.fromString(k), sec.getString(k)); } catch (IllegalArgumentException ignored) {} });
    }

    public void save() {
        playerTags.forEach((uuid, tag) -> dataConfig.set("players." + uuid, tag));
        try { dataConfig.save(dataFile); } catch (IOException ignored) {}
    }

    public void setTag(Player p, String tagId) {
        playerTags.put(p.getUniqueId(), tagId);
        dataConfig.set("players." + p.getUniqueId(), tagId);
        try { dataConfig.save(dataFile); } catch (IOException ignored) {}
    }

    public void removeTag(Player p) {
        playerTags.remove(p.getUniqueId());
        dataConfig.set("players." + p.getUniqueId(), null);
        try { dataConfig.save(dataFile); } catch (IOException ignored) {}
    }

    public String getTagId(Player p)    { return playerTags.get(p.getUniqueId()); }
    public Tag getTagById(String id)    { return tags.stream().filter(t -> t.getId().equals(id)).findFirst().orElse(null); }
    public List<Tag> getAllTags()       { return Collections.unmodifiableList(tags); }
    public List<Tag> getAvailable(Player p) { return tags.stream().filter(t -> p.hasPermission(t.getPermission())).toList(); }

    public String getActiveTagFormatted(Player p, TeamTagManager ttm) {
        String tagId = playerTags.get(p.getUniqueId());
        if (tagId == null) return null;
        if (tagId.startsWith("team_")) {
            var tt = ttm.getTeamTag(p.getUniqueId());
            return tt != null ? tt.getFormatted() : null;
        }
        Tag t = getTagById(tagId);
        return t != null ? t.getName().replace("&", "\u00a7") : null;
    }

    public String formatMsg(String key) {
        String prefix = plugin.getConfig().getString("messages.prefix", "&8[&6Tags&8] ");
        String msg    = plugin.getConfig().getString("messages." + key, "&cUnbekannt.");
        return ColorUtil.colorize(prefix + msg);
    }

    public String formatMsg(String key, Map<String, String> placeholders) {
        String prefix = plugin.getConfig().getString("messages.prefix", "&8[&6Tags&8] ");
        String msg    = plugin.getConfig().getString("messages." + key, "&cUnbekannt.");
        for (var e : placeholders.entrySet()) msg = msg.replace("{" + e.getKey() + "}", e.getValue());
        return ColorUtil.colorize(prefix + msg);
    }
}
